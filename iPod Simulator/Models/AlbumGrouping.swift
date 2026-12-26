import UIKit
import MusicKit

/// Groups songs without separating a group's metadata from its song indices.
enum AlbumGrouping {
	private struct Key: Hashable {
		let name: String
		let albumArtist: String
		let artwork_data: Data?
		let libraryArtwork: URL?
	}

	private struct Group {
		let name: String
		let artwork: UIImage?
		var song_indices: [Int]
	}

	static func make_albums(from songs: [Song]) -> [AlbumGroup]
	{
		group_songs_by_album(songs).map { group in
			AlbumGroup(
				name: group.name,
				artist: album_artist(for: group, songs: songs),
				artwork: group.artwork,
				song_indices: group.song_indices
			)
		}.sorted(by: comes_before)
	}

	private static func group_songs_by_album(_ songs: [Song]) -> [Group]
	{
		var positions: [Key: Int] = [:]
		var groups: [Group] = []
		for (index, song) in songs.enumerated() {
			let trimmed = song.album.trimmingCharacters(
				in: .whitespacesAndNewlines)
			let name = trimmed.isEmpty ? "未知专辑" : trimmed
			let key = Key(
				name: name,
				albumArtist: song.albumArtist
					.trimmingCharacters(
						in: .whitespacesAndNewlines),
				artwork_data: song.artwork?.pngData(),
				libraryArtwork: song.musicItem?.artwork?.url(
					width: 100, height: 100))
			if let position = positions[key] {
				groups[position].song_indices.append(index)
			} else {
				positions[key] = groups.count
				groups.append(
					Group(
						name: name,
						artwork: song.artwork,
						song_indices: [index]))
			}
		}
		return groups
	}

	private static func album_artist(for group: Group, songs: [Song])
		-> String
	{
		if let first = group.song_indices.first {
			let albumArtist = songs[first].albumArtist
				.trimmingCharacters(in: .whitespacesAndNewlines)
			if !albumArtist.isEmpty {
				return albumArtist
			}
		}
		let artists = Set(group.song_indices.map { songs[$0].artist })
		if artists.count == 1, let artist = artists.first {
			return artist
		}
		return "多位艺术家"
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
