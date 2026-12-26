import Foundation
import MusicKit

/// Only the user-authorized library. Do not search the public catalog.
@MainActor
protocol PersonalMusic: AnyObject {
	var authorization: MusicAuthorization.Status { get }
	func requestAccess() async -> MusicAuthorization.Status
	func library() async throws -> LibrarySnapshot
	func prepare(_ songs: [Song], startingAt offset: Int) async throws
	func setModes(shuffle: Bool, repeatMode: RepeatMode)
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
	private var entryOffsets: [String: Int] = [:]
	private var songOffsets: [MusicItemID: Int] = [:]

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

	struct AlbumInfo: Sendable {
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
		entryOffsets = Dictionary(
			entries.enumerated().map { ($1.id, $0) },
			uniquingKeysWith: { first, _ in first })
		songOffsets = Dictionary(
			items.enumerated().map { ($1.id, $0) },
			uniquingKeysWith: { first, _ in first })
		player.queue = ApplicationMusicPlayer.Queue(
			entries, startingAt: entries[offset])
		try await ApplicationMusicPlayer.shared.prepareToPlay()
	}

	func setModes(shuffle: Bool, repeatMode: RepeatMode)
	{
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
		player.stop()
		entryOffsets.removeAll()
		songOffsets.removeAll()
	}
	func seek(_ seconds: TimeInterval)
	{
		player.playbackTime = seconds
	}

	func snapshot() -> MusicSnapshot
	{
		let current = player.queue.currentEntry
		let position =
			current.flatMap { entryOffsets[$0.id] }
			?? current?.item.flatMap { songOffsets[$0.id] }
		let status = player.state.playbackStatus
		return MusicSnapshot(
			position: position, time: player.playbackTime,
			playing: status == .playing || status == .seekingForward
				|| status == .seekingBackward)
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
