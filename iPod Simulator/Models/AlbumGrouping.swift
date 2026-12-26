import UIKit

enum AlbumGrouping {
	private struct Title: Hashable {
		let album: String
		let artist: String

		init(_ album: String, _ artist: String)
		{
			self.album = Self.normalized(album)
			self.artist = Self.normalized(artist)
		}

		private static func normalized(_ text: String) -> String
		{
			text.split(whereSeparator: \.isWhitespace).joined(
				separator: " "
			).lowercased()
		}
	}

	private enum Key: Hashable {
		case library(String)
		case metadata(Title)
		case local(Title)
		case compilation(String, Data?)
	}

	static func make_albums(from songs: [Song]) -> [AlbumGroup]
	{
		// Some playlist-only songs do not have an album relationship. Join a
		// known release by metadata only when it identifies exactly one album.
		var releases: [Title: Set<String>] = [:]
		var performers: [String: Set<String>] = [:]
		for song in songs {
			if song.libraryTrack == nil && song.musicItem == nil {
				let title = Title(song.album, song.artist)
				performers[title.album, default: []].insert(
					title.artist)
				continue
			}
			guard let id = song.libraryTrack?.albumID, !id.isEmpty
			else {
				continue
			}
			for artist in [song.albumArtist, song.artist]
			where !artist.isEmpty {
				releases[Title(song.album, artist), default: []]
					.insert(id)
			}
		}

		var indices: [Key: [Int]] = [:]
		var order: [Key] = []
		for (index, song) in songs.enumerated() {
			let key = key(
				for: song, releases: releases,
				performers: performers)
			if indices[key] == nil {
				order.append(key)
			}
			indices[key, default: []].append(index)
		}

		return order.compactMap { key -> AlbumGroup? in
			guard var rows = indices[key], let first = rows.first
			else {
				return nil
			}
			// Sorting the indices preserves the original library and playlist queues.
			if songs[first].libraryTrack != nil {
				rows.sort {
					trackOrder(songs[$0], $0)
						< trackOrder(songs[$1], $1)
				}
			}
			let cover = rows.first { songs[$0].hasArtwork }
			let name =
				rows.lazy.map {
					songs[$0].album.trimmingCharacters(
						in: .whitespacesAndNewlines)
				}
				.first { !$0.isEmpty } ?? "未知专辑"
			return AlbumGroup(
				name: name, artist: albumArtist(rows, songs),
				artwork: cover.flatMap { songs[$0].artwork },
				artworkIndex: cover, song_indices: rows)
		}.sorted(by: comes_before)
	}

	private static func key(
		for song: Song, releases: [Title: Set<String>],
		performers: [String: Set<String>]
	) -> Key
	{
		let artist = song.albumArtist.trimmingCharacters(
			in: .whitespacesAndNewlines)
		if song.libraryTrack != nil || song.musicItem != nil {
			if let id = song.libraryTrack?.albumID, !id.isEmpty {
				return .library(id)
			}
			let title = Title(
				song.album,
				artist.isEmpty ? song.artist : artist)
			if let matches = releases[title], matches.count == 1,
				let id = matches.first {
				return .library(id)
			}
			return .metadata(title)
		}
		let title = Title(
			song.album, artist.isEmpty ? song.artist : artist)
		if !artist.isEmpty
			|| (!title.album.isEmpty
				&& performers[title.album]?.count == 1) {
			return .local(title)
		}
		// Preserve the existing local compilation fallback only for ambiguous
		// tags. A library artwork URL never participates in album identity.
		return .compilation(title.album, song.artwork?.pngData())
	}

	private static func trackOrder(_ song: Song, _ index: Int) -> (
		Int, Int, Int
	)
	{
		let disc = song.libraryTrack?.disc ?? 1
		let number = song.libraryTrack?.number ?? 0
		return (max(1, disc), number > 0 ? number : Int.max, index)
	}

	private static func albumArtist(_ indices: [Int], _ songs: [Song])
		-> String
	{
		for row in indices {
			let artist = songs[row].albumArtist.trimmingCharacters(
				in: .whitespacesAndNewlines)
			if !artist.isEmpty {
				return artist
			}
		}
		let artists = Set(indices.map { songs[$0].artist })
		return artists.count == 1 ? artists.first ?? "" : "多位艺术家"
	}

	private static func comes_before(_ lhs: AlbumGroup, _ rhs: AlbumGroup)
		-> Bool
	{
		let order = lhs.artist.localizedCaseInsensitiveCompare(
			rhs.artist)
		if order == .orderedSame {
			return lhs.name.localizedCaseInsensitiveCompare(
				rhs.name) == .orderedAscending
		}
		return order == .orderedAscending
	}
}
