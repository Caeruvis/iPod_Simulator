import SwiftUI
import MusicKit

struct Allsongs: View {
	@EnvironmentObject private var vm: MusicPlayerViewModel
	@EnvironmentObject private var menu: MenuCase
	let group: TrackGroup

	var body: some View {
		if group.indices.isEmpty {
			ClassicEmpty()
		} else {
			ClassicRows(count: group.indices.count, capacity: 4) {
				row in
				let index = group.indices[row]
				if vm.songs.indices.contains(index) {
					let song = vm.songs[index]
					HStack(spacing: 9) {
						TrackArtwork(
							song: song, size: 40)
						VStack(
							alignment: .leading,
							spacing: 3
						) {
							Text(song.name).font(
								.system(
									size:
										15,
									weight:
										.medium
								))
							Text(
								[
									song
										.artist,
									song
										.album
								].filter {
									!$0
										.isEmpty
								}.joined(
									separator:
										" · "
								)
							)
							.font(.system(size: 12))
							.opacity(0.78)
						}.lineLimit(1)
						Spacer(minLength: 0)
						if index
							== vm.current_song_index
							&& vm.is_playing {
							Image(
								systemName:
									"speaker.wave.2.fill"
							).font(.caption)
						}
						if row == menu.selected_index {
							Image(
								systemName:
									"chevron.right"
							).font(.caption)
						}
					}.padding(.horizontal, 9)
				}
			}
		}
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
			} else if let artwork = song?.musicItem?.artwork {
				ArtworkImage(artwork, width: size, height: size)
			}
		}
		.frame(width: size, height: size)
		.clipped()
		.accessibilityHidden(true)
	}
}
