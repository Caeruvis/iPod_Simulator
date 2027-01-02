import Foundation
import Combine
import MusicKit

/// Only the user-authorized library. Do not search the public catalog.
@MainActor
protocol PersonalMusic: AnyObject {
	var authorization: MusicAuthorization.Status { get }
	func requestAccess() async -> MusicAuthorization.Status
	func library() async throws -> LibrarySnapshot
	func prepare(_ songs: [Song], startingAt offset: Int) async throws
	var playbackChanged: (@MainActor () -> Void)? { get set }
	func setModes(shuffle: Bool, repeatMode: RepeatMode, albumOrder: [Int]?)
	func play() async throws
	func pause()
	func stop()
	func seek(_ seconds: TimeInterval)
	func snapshot() -> MusicSnapshot
}

struct MusicSnapshot {
	var position: Int?
	var time: TimeInterval
	var playing: Bool
}

@MainActor
final class AppleMusicService: PersonalMusic {
	private var player: ApplicationMusicPlayer { .shared }
	var playbackChanged: (@MainActor () -> Void)?
	private var playbackEvents: AnyCancellable?
	private var index = MusicQueueIndex()
	private var albumOrder: [Int]?
	private var observedQueue: ApplicationMusicPlayer.Queue?

	var authorization: MusicAuthorization.Status {
		MusicAuthorization.currentStatus
	}

	func requestAccess() async -> MusicAuthorization.Status
	{
		await MusicAuthorization.request()
	}

	func library() async throws -> LibrarySnapshot
	{
		guard authorization == .authorized else {
			throw MusicError.permission
		}
		return try await Self.readLibrary()
	}

	private nonisolated static func items<T: MusicLibraryRequestable>(
		_ type: T.Type
	) async throws -> [T]
	{
		var request = MusicLibraryRequest<T>()
		request.limit = 100
		var result: [T] = []
		repeat {
			try Task.checkCancellation()
			let batch = try await request.response().items
			result.append(contentsOf: batch)
			guard batch.count == request.limit else {
				break
			}
			request.offset += batch.count
		} while true
		return result
	}

	struct AlbumInfo: Sendable, Codable {
		let id: String
		let title: String
		let artist: String
		let artwork: MusicKit.Artwork?
	}

	/// Query library relationships in batches. Never fetch a catalog album per track.
	private nonisolated static func albumInfo(for songs: [MusicKit.Song])
		async throws
		-> [MusicItemID: AlbumInfo]
	{
		var result: [MusicItemID: AlbumInfo] = [:]
		for first in stride(from: 0, to: songs.count, by: 100) {
			try Task.checkCancellation()
			let ids = songs[first...].prefix(100).map(\.id).filter {
				result[$0] == nil
			}
			guard !ids.isEmpty else {
				continue
			}
			var request = MusicLibrarySectionedRequest<
				MusicKit.Album, MusicKit.Song
			>()
			request.filterItems(matching: \.id, memberOf: ids)
			do {
				let response = try await request.response()
				for section in response.sections {
					let album = AlbumInfo(
						id: section.id.rawValue,
						title: section.title,
						artist: section.artistName,
						artwork: section.artwork)
					for track in section.items {
						result[track.id] = album
					}
				}
			} catch {
				try Task.checkCancellation()
				// An optional metadata failure must not hide playable songs.
				continue
			}
		}
		return result
	}

	nonisolated static func mapLibrary(
		_ songs: [MusicKit.Song],
		albums: [MusicItemID: AlbumInfo]
	) -> [Song]
	{
		songs.map { item in
			let album =
				albums[item.id]
				?? item.albums?.first.map {
					AlbumInfo(
						id: $0.id.rawValue,
						title: $0.title,
						artist: $0.artistName,
						artwork: $0.artwork)
				}
			let track = LibraryAlbumTrack(
				albumID: album?.id, disc: item.discNumber,
				number: item.trackNumber,
				artwork: album?.artwork)
			return Song(
				name: item.title, artist: item.artistName,
				file_name: "",
				duration: item.duration ?? 0,
				album: album?.title ?? item.albumTitle ?? "",
				genre: item.genreNames.first ?? "",
				composer: item.composerName ?? "",
				musicItem: item,
				albumArtist: album?.artist ?? "",
				libraryTrack: track)
		}
	}

	private nonisolated static func readLibrary() async throws
		-> LibrarySnapshot
	{
		var songs = try await items(MusicKit.Song.self)
		var positions = Dictionary(
			songs.enumerated().map { ($1.id, $0) },
			uniquingKeysWith: { first, _ in first })
		var groups: [TrackGroup] = []
		var unavailable = false
		do {
			for list in try await items(MusicKit.Playlist.self) {
				try Task.checkCancellation()
				do {
					let detailed = try await list.with(
						[.tracks],
						preferredSource: .library)
					var batch = detailed.tracks
					var indices: [Int] = []
					while let tracks = batch {
						try Task.checkCancellation()
						for case .song(let item)
							in tracks {
							if let existing =
								positions[
									item.id] {
								indices.append(
									existing
								)
							} else {
								// A playlist may contain songs not separately saved.
								positions[
									item.id] =
									songs
									.count
								indices.append(
									songs
										.count
								)
								songs.append(
									item)
							}
						}
						batch =
							tracks.hasNextBatch
							? try await tracks
								.nextBatch()
							: nil
					}
					groups.append(
						TrackGroup(
							id: "apple/"
								+ list.id
								.rawValue,
							name: list.name,
							indices: indices))
				} catch {
					try Task.checkCancellation()
					unavailable = true
				}
			}
		} catch {
			try Task.checkCancellation()
			unavailable = true
		}
		let albums = try await albumInfo(for: songs)
		let mapped = mapLibrary(songs, albums: albums)
		if mapped.isEmpty && unavailable {
			throw MusicError.library
		}
		return LibrarySnapshot(
			songs: mapped, playlists: groups,
			warning: unavailable
				? "部分 Apple Music 播放列表读取失败，可在设置中重试。" : nil)
	}

	func prepare(_ songs: [Song], startingAt offset: Int) async throws
	{
		guard authorization == .authorized else {
			throw MusicError.permission
		}
		let items = songs.compactMap(\.musicItem)
		guard items.count == songs.count, items.indices.contains(offset)
		else {
			throw MusicError.unavailable
		}
		let entries = items.map { MusicPlayer.Queue.Entry($0) }
		index = MusicQueueIndex(items: items, entries: entries)
		albumOrder = nil
		player.queue = ApplicationMusicPlayer.Queue(
			entries, startingAt: entries[offset])
		try await ApplicationMusicPlayer.shared.prepareToPlay()
		let live = Array(player.queue.entries)
		index.bind(live, order: Array(items.indices))
		observePlayback()
	}

	private func observePlayback()
	{
		let queue = player.queue
		observedQueue = queue
		// These are *will* change publishers. Read the new value on the next
		// main actor turn, even if MusicKit posted from a background thread.
		playbackEvents = queue.objectWillChange
			.merge(with: player.state.objectWillChange)
			.sink { @Sendable [weak self] _ in
				Task { @MainActor [weak self] in
					self?.playbackChanged?()
				}
			}
	}

	func setModes(shuffle: Bool, repeatMode: RepeatMode, albumOrder: [Int]?)
	{
		if self.albumOrder != albumOrder {
			if player.state.shuffleMode == .songs {
				player.state.shuffleMode = .off
			}
			// Move existing entries, keeping the current entry and its elapsed time.
			let queue = player.queue
			let entries = Array(queue.entries)
			let order = albumOrder ?? Array(entries.indices)
			let previous = self.albumOrder ?? Array(entries.indices)
			if previous.count == entries.count,
				order.count == entries.count,
				Set(order) == Set(entries.indices) {
				var original = entries
				for (i, position) in previous.enumerated() {
					original[position] = entries[i]
				}
				let arranged = order.map { original[$0] }
				index.bind(arranged, order: order)
				self.albumOrder = albumOrder
				queue.entries = .init(arranged)
			}
		}
		player.state.shuffleMode = shuffle ? .songs : .off
		switch repeatMode {
		case .off:
			player.state.repeatMode = MusicPlayer.RepeatMode.none
		case .all:
			player.state.repeatMode = .all
		case .one:
			player.state.repeatMode = .one
		}
	}

	func play() async throws
	{
		try await ApplicationMusicPlayer.shared.play()
	}
	func pause()
	{
		player.pause()
	}
	func stop()
	{
		playbackEvents = nil
		observedQueue = nil
		index = MusicQueueIndex()
		albumOrder = nil
		player.stop()
	}
	func seek(_ seconds: TimeInterval)
	{
		player.playbackTime = seconds
	}

	func snapshot() -> MusicSnapshot
	{
		let queue = player.queue
		if queue !== observedQueue {
			observePlayback()
		}
		let position = queue.currentEntry.flatMap { current in
			index.resolve(
				entryID: current.id,
				songID: current.item?.id.rawValue
					?? (current.transientItem
					as? MusicKit.Song)?.id.rawValue,
				name: current.title, artist: current.subtitle,
				liveIndex: queue.entries.enumerated().first(
					where: { $0.element.id == current.id })?
					.offset)
		}
		let status = player.state.playbackStatus
		return MusicSnapshot(
			position: position, time: player.playbackTime,
			playing: status == .playing || status == .seekingForward
				|| status == .seekingBackward)
	}
}

/// A disposable index of MusicKit metadata. Never store audio or local file paths.
actor AppleMusicCache {
	static let shared = AppleMusicCache(
		url: URL.cachesDirectory.appending(path: "AppleMusic-v1.json"))

	private let url: URL

	init(url: URL)
	{
		self.url = url
	}

	private struct Index: Codable {
		let songs: [MusicKit.Song]
		let albums: [String: AppleMusicService.AlbumInfo]
		let playlists: [TrackGroup]
	}

	func read() -> LibrarySnapshot?
	{
		guard !Task.isCancelled,
			let data = try? Data(
				contentsOf: url, options: .mappedIfSafe),
			let index = try? JSONDecoder().decode(
				Index.self, from: data),
			!index.songs.isEmpty,
			index.playlists.allSatisfy({ list in
				list.indices.allSatisfy(
					index.songs.indices.contains)
			})
		else {
			return nil
		}
		var albums: [MusicItemID: AppleMusicService.AlbumInfo] = [:]
		for (id, album) in index.albums {
			albums[MusicItemID(id)] = album
		}
		return LibrarySnapshot(
			songs: AppleMusicService.mapLibrary(
				index.songs, albums: albums),
			playlists: index.playlists)
	}

	func save(_ library: LibrarySnapshot)
	{
		guard !Task.isCancelled, library.warning == nil else {
			return
		}
		guard !library.songs.isEmpty else {
			remove()
			return
		}
		var items: [MusicKit.Song] = []
		var albums: [String: AppleMusicService.AlbumInfo] = [:]
		for song in library.songs {
			// Dropping a track would invalidate every subsequent playlist index.
			guard let item = song.musicItem else {
				return
			}
			items.append(item)
			if let id = song.libraryTrack?.albumID {
				albums[item.id.rawValue] = .init(
					id: id, title: song.album,
					artist: song.albumArtist,
					artwork: song.libraryTrack?.artwork)
			}
		}
		let index = Index(
			songs: items, albums: albums,
			playlists: library.playlists)
		guard let data = try? JSONEncoder().encode(index),
			!Task.isCancelled
		else {
			return
		}
		try? FileManager.default.createDirectory(
			at: url.deletingLastPathComponent(),
			withIntermediateDirectories: true)
		try? data.write(to: url, options: .atomic)
	}

	func remove()
	{
		try? FileManager.default.removeItem(at: url)
	}
}

enum MusicError: LocalizedError {
	case permission, unavailable, library

	var errorDescription: String? {
		switch self {
		case .permission:
			"没有 Apple Music 访问权限，请在系统设置中允许。"
		case .unavailable:
			"这首歌暂时无法播放，请检查曲目或订阅状态。"
		case .library:
			"无法读取 Apple Music 个人曲库，请稍后重试。"
		}
	}
}

extension MusicAuthorization.Status {
	var title: String {
		switch self {
		case .notDetermined:
			"尚未授权"
		case .denied:
			"已拒绝"
		case .restricted:
			"访问受限"
		case .authorized:
			"已允许"
		@unknown default:
			"未知"
		}
	}
}
