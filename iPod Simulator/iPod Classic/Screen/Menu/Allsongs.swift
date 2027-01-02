import SwiftUI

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
	@EnvironmentObject private var menu: MenuCase

	var body: some View {
		HStack(alignment: .top) {
			ClassicArtwork(song: song, size: 40)

			VStack(alignment: .leading, spacing: 4) {
				Text(song.name).font(.iPod(17))
				Text("\(song.artist) - \(song.album)").font(
					.iPod(12))
			}
			.lineLimit(1)
			Spacer(minLength: 0)
			if selected {
				Image(systemName: "chevron.right")
			}
		}
		.padding(.horizontal)
		.frame(height: 48)
		.accessibilityValue(playing ? menu.label("正在播放") : "")
	}
}
