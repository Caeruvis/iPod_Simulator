import SwiftUI
import MusicKit

struct Allsongs: View {
	@EnvironmentObject private var vm: MusicPlayerViewModel
	let group: TrackGroup
	let page: ClassicPage

	var body: some View {
		if group.indices.isEmpty {
			ClassicEmpty()
		} else {
			ClassicRows(count: group.indices.count, page: page) {
				row in
				let index = group.indices[row]
				if vm.songs.indices.contains(index) {
					SongRowView(
						song: vm.songs[index],
						selected: row == page.cursor,
						playing: index
							== vm.current_song_index
							&& vm.is_playing)
				}
			}
		}
	}
}

private struct SongRowView: View {
	let song: Song
	let selected: Bool
	let playing: Bool

	var body: some View {
		HStack(alignment: .top) {
			if song.hasArtwork {
				TrackArtwork(song: song, size: 40)
			} else {
				Rectangle().fill(.gray).frame(
					width: 40, height: 40)
			}

			VStack(alignment: .leading, spacing: 4) {
				Text(song.name).font(.body)
				Text("\(song.artist) - \(song.album)").font(
					.caption)
			}
			.lineLimit(1)
			Spacer(minLength: 0)
			if playing {
				Image(systemName: "speaker.wave.2.fill").font(
					.caption)
			}
			if selected {
				Image(systemName: "chevron.right")
			}
		}
		.padding(.horizontal)
		.frame(height: 48)
	}
}

struct TrackArtwork: View {
	let song: Song?
	let size: CGFloat

	var body: some View {
		ZStack {
			LinearGradient(
				colors: [
					Color(white: 0.9), Color(white: 0.64)
				],
				startPoint: .topLeading,
				endPoint: .bottomTrailing)
			Image(systemName: "music.note").font(
				.system(size: size * 0.48)
			).foregroundStyle(Color(white: 0.38))
			if let image = song?.artwork {
				Image(uiImage: image).resizable().scaledToFill()
			} else if let artwork = song?.musicArtwork {
				ArtworkImage(artwork, width: size, height: size)
			}
		}
		.frame(width: size, height: size)
		.clipped()
		.accessibilityHidden(true)
	}
}
