import AVFoundation
import Foundation
import MusicKit
import UIKit

enum LibrarySource: String {
	case local = "本地"
	case appleMusic = "Apple Music"
}

enum LibraryState: Equatable {
	case loading, empty, ready
	case failed(String)

	var message: String {
		switch self {
		case .loading:
			"正在读取曲库…"
		case .empty:
			"暂无歌曲"
		case .ready:
			""
		case .failed(let message):
			message
		}
	}
}

enum MediaKind: String, CaseIterable {
	case music = "音乐"
	case audiobook = "有声读物"
	case podcast = "Podcast"
	case photo = "照片"
	case video = "视频"

	var extensions: Set<String> {
		switch self {
		case .photo:
			["jpeg", "jpg", "heic", "heif", "png", "webp"]
		case .video:
			["mp4", "m4v", "mov", "avi", "mkv"]
		default:
			[
				"mp3", "m4a", "m4b", "aac", "aiff", "aif",
				"caf", "wav", "flac"
			]
		}
	}
}

/// Library album identity and playback order are independent of per-song artwork.
struct LibraryAlbumTrack: Equatable {
	var albumID: String?
	var disc: Int?
	var number: Int?
	var artwork: MusicKit.Artwork?
}

struct Song: Identifiable {
	let name: String
	let artist: String
	let file_name: String
	let duration: TimeInterval
	var artwork: UIImage?
	var album = ""
	var genre = ""
	var composer = ""
	var kind: MediaKind = .music
	var localURL: URL?
	var musicItem: MusicKit.Song?
	var albumArtist = ""
	var libraryTrack: LibraryAlbumTrack?
	var lyrics: [String] = []

	// Never persist a sandbox path or use the display title as identity.
	var id: String {
		if let musicItem {
			return "apple/" + musicItem.id.rawValue
		}
		return "local/" + file_name
	}

	var url: URL? {
		localURL
			?? Bundle.main.url(
				forResource: file_name, withExtension: nil)
	}

	var canMix: Bool {
		kind == .music && (musicItem != nil || duration > 0)
	}
	var musicArtwork: MusicKit.Artwork? {
		musicItem?.artwork ?? libraryTrack?.artwork
	}
	var hasArtwork: Bool { artwork != nil || musicArtwork != nil }
	var allowsResume: Bool { kind == .podcast || kind == .audiobook }

	static func load(from file_name: String) async -> Song?
	{
		guard
			let url = Bundle.main.url(
				forResource: file_name, withExtension: nil)
		else {
			return nil
		}
		return await read(url, key: file_name, kind: .music)
	}

	static func read(_ url: URL, key: String, kind: MediaKind) async -> Song
	{
		let asset = AVURLAsset(url: url)
		let seconds = (try? await asset.load(.duration).seconds) ?? 0
		var title = url.deletingPathExtension().lastPathComponent
		var artist = "未知艺人"
		var album = ""
		var albumArtist = ""
		var composer = ""
		var genre = ""
		var image: UIImage?
		let common = (try? await asset.load(.commonMetadata)) ?? []
		for item in common {
			if item.commonKey == .commonKeyArtwork {
				if let data = try? await item.load(.dataValue) {
					image = await UIImage(data: data)?
						.byPreparingThumbnail(
							ofSize: CGSize(
								width: 360,
								height: 360))
				}
			} else if let value = try? await item.load(
				.stringValue), !value.isEmpty {
				switch item.commonKey {
				case .commonKeyTitle:
					title = value
				case .commonKeyArtist:
					artist = value
				case .commonKeyAlbumName:
					album = value
				default:
					break
				}
			}
		}
		let metadata = (try? await asset.load(.metadata)) ?? []
		for item in metadata {
			switch item.identifier {
			case .id3MetadataComposer, .iTunesMetadataComposer,
				.quickTimeMetadataComposer:
				composer =
					(try? await item.load(.stringValue))
					?? composer
			case .id3MetadataContentType, .iTunesMetadataUserGenre,
				.quickTimeMetadataGenre:
				genre =
					(try? await item.load(.stringValue))
					?? genre
			case .iTunesMetadataAlbumArtist:
				albumArtist =
					(try? await item.load(.stringValue))
					?? albumArtist
			default:
				break
			}
		}

		var effectiveKind = kind
		if kind == .music {
			if ["podcast", "podcasts", "播客"].contains(
				genre.lowercased()) {
				effectiveKind = .podcast
			} else if url.pathExtension.lowercased() == "m4b"
				|| ["audiobook", "audiobooks", "有声读物"].contains(
					genre.lowercased()) {
				effectiveKind = .audiobook
			}
		}
		let text = (try? await asset.load(.lyrics)) ?? ""
		let lyrics = text.trimmingCharacters(
			in: .whitespacesAndNewlines
		).components(separatedBy: .newlines)
		return Song(
			name: title, artist: artist, file_name: key,
			duration: seconds.isFinite ? max(0, seconds) : 0,
			artwork: image,
			album: album, genre: genre, composer: composer,
			kind: effectiveKind,
			localURL: url, albumArtist: albumArtist,
			lyrics: lyrics == [""] ? [] : lyrics)
	}
}

struct AlbumGroup: Identifiable {
	let id = UUID()
	let name: String
	let artist: String
	let artwork: UIImage?
	let artworkIndex: Int?
	let song_indices: [Int]
}

struct TrackGroup: Identifiable, Hashable, Codable {
	let id: String
	let name: String
	let indices: [Int]

	// Keep the library's indices intact. Only Classic's Songs list and a
	// queue started there use this title order; albums and saved lists keep theirs.
	static func byTitle(_ songs: [Song]) -> Self
	{
		let names = songs.map {
			$0.name.trimmingCharacters(in: .whitespacesAndNewlines)
		}
		let order = songs.indices.sorted { a, b in
			let title = names[a].localizedStandardCompare(names[b])
			if title != .orderedSame {
				return title == .orderedAscending
			}
			let artist = songs[a].artist.localizedStandardCompare(
				songs[b].artist)
			if artist != .orderedSame {
				return artist == .orderedAscending
			}
			return a < b
		}
		return Self(id: "all", name: "所有歌曲", indices: order)
	}

	static func all(_ songs: [Song]) -> Self
	{
		Self(id: "all", name: "所有歌曲", indices: Array(songs.indices))
	}
}

enum MusicCategory: String, CaseIterable {
	case playlists = "播放列表"
	case artists = "艺人"
	case albums = "专辑"
	case genres = "类型"
	case composers = "作曲者"
	case books = "有声读物"
	case podcasts = "Podcast"

	func groups(
		in songs: [Song], albums: [AlbumGroup], playlists: [TrackGroup]
	) -> [TrackGroup]
	{
		switch self {
		case .playlists:
			return playlists
		case .albums:
			return albums.map {
				TrackGroup(
					id: "album/" + $0.id.uuidString,
					name: $0.name, indices: $0.song_indices)
			}
		default:
			break
		}

		var groups = [String: [Int]]()
		for (index, song) in songs.enumerated() {
			let value: String
			switch self {
			case .artists:
				value = song.artist
			case .genres:
				value = song.genre
			case .composers:
				value = song.composer
			case .books, .podcasts:
				guard
					song.kind
						== (self == .books
							? .audiobook : .podcast)
				else {
					continue
				}
				value =
					song.album.isEmpty
					? song.artist : song.album
			default:
				continue
			}
			let trimmed = value.trimmingCharacters(
				in: .whitespacesAndNewlines)
			let key = trimmed.isEmpty ? "未知" + rawValue : trimmed
			groups[key, default: []].append(index)
		}
		return groups.keys.sorted {
			$0.localizedStandardCompare($1) == .orderedAscending
		}
		.map {
			TrackGroup(
				id: rawValue + "/" + $0, name: $0,
				indices: groups[$0] ?? [])
		}
	}
}

struct LibrarySnapshot {
	var songs: [Song] = []
	var playlists: [TrackGroup] = []
	var pictures: [URL] = []
	var videos: [URL] = []
	var warning: String?
}

struct SavedPlaylist: Codable, Identifiable {
	var id = UUID().uuidString
	let name: String
	let tracks: [String]

	func resolve(_ songs: [Song]) -> TrackGroup
	{
		let positions = Dictionary(
			songs.enumerated().map { ($1.id, $0) },
			uniquingKeysWith: { first, _ in first })
		return TrackGroup(
			id: id, name: name,
			indices: tracks.compactMap { positions[$0] })
	}
}

/// The application bundle stays read-only. User-selected copies live under Documents.
struct LocalMedia {
	let bundle: URL
	let documents: URL

	static var current: Self {
		Self(
			bundle: Bundle.main.resourceURL
				?? Bundle.main.bundleURL,
			documents: URL.documentsDirectory.appending(
				path: "Media", directoryHint: .isDirectory))
	}

	private static let sounds: Set<String> = [
		"sn00", "sn01", "sn02", "sn03", "sn04", "sn06", "sn07", "bn00",
		"en00"
	]

	private func files(in folder: URL) throws -> [URL]
	{
		try FileManager.default.contentsOfDirectory(
			at: folder, includingPropertiesForKeys: nil,
			options: [.skipsHiddenFiles]
		).sorted {
			$0.lastPathComponent.localizedStandardCompare(
				$1.lastPathComponent) == .orderedAscending
		}
	}

	func load(includeAudio: Bool = true) async throws -> LibrarySnapshot
	{
		var result = LibrarySnapshot()
		for file in try files(in: bundle) {
			try Task.checkCancellation()
			let ext = file.pathExtension.lowercased()
			let name = file.deletingPathExtension()
				.lastPathComponent
			if includeAudio
				&& MediaKind.music.extensions.contains(ext) {
				if ext == "wav" && Self.sounds.contains(name) {
					continue
				}
				result.songs.append(
					await Song.read(
						file,
						key: file.lastPathComponent,
						kind: .music))
			} else if MediaKind.video.extensions.contains(ext) {
				result.videos.append(file)
			} else if MediaKind.photo.extensions.contains(ext),
				!name.hasPrefix("AppIcon") {
				result.pictures.append(file)
			}
		}
		for kind in MediaKind.allCases {
			if !includeAudio && kind != .photo && kind != .video {
				continue
			}
			let folder = documents.appending(
				path: kind.rawValue, directoryHint: .isDirectory
			)
			guard
				FileManager.default.fileExists(
					atPath: folder.path)
			else {
				continue
			}
			for file in try files(in: folder)
			where kind.extensions.contains(
				file.pathExtension.lowercased()) {
				try Task.checkCancellation()
				switch kind {
				case .photo:
					result.pictures.append(file)
				case .video:
					result.videos.append(file)
				default:
					let key =
						kind.rawValue + "/"
						+ file.lastPathComponent
					result.songs.append(
						await Song.read(
							file, key: key,
							kind: kind))
				}
			}
		}
		return result
	}

	func importFiles(_ urls: [URL], kind: MediaKind) async throws
		-> [String]
	{
		let folder = documents.appending(
			path: kind.rawValue, directoryHint: .isDirectory)
		let manager = FileManager.default
		try manager.createDirectory(
			at: folder, withIntermediateDirectories: true)
		var failures = [String]()
		for url in urls {
			try Task.checkCancellation()
			let scoped = url.startAccessingSecurityScopedResource()
			defer {
				if scoped {
					url.stopAccessingSecurityScopedResource()
				}
			}
			let ext = url.pathExtension
			let file = try? url.resourceValues(forKeys: [
				.isRegularFileKey, .isSymbolicLinkKey
			])
			guard file?.isRegularFile == true,
				file?.isSymbolicLink != true,
				kind.extensions.contains(ext.lowercased())
			else {
				failures.append(url.lastPathComponent)
				continue
			}
			var destination = folder.appending(
				component: url.lastPathComponent)
			var suffix = 2
			while manager.fileExists(atPath: destination.path) {
				let name = url.deletingPathExtension()
					.lastPathComponent
				destination = folder.appending(
					component: "\(name) (\(suffix)).\(ext)")
				suffix += 1
			}
			do {
				try manager.copyItem(at: url, to: destination)
			} catch {
				failures.append(url.lastPathComponent)
			}
		}
		return failures
	}
}
