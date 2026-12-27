import SwiftUI

struct NanoGenius: View {
	@EnvironmentObject private var vm: MusicPlayerViewModel
	@EnvironmentObject private var nano: NanoState

	var body: some View {
		ZStack {
			if nano.mixes.isEmpty {
				NanoEmpty(message: "没有可混曲的歌曲")
			} else {
				NanoPanels(
					count: nano.mixes.count,
					selection: nano.mixPage
				) { page in
					cover(nano.mixes[page])
				}
				// Only show a short window of dots, even with a large personal library.
				let count = min(nano.mixes.count, 9)
				let start = max(
					0,
					min(
						nano.mixPage - count / 2,
						nano.mixes.count - count))
				NanoDots(
					count: count,
					selected: nano.mixPage - start
				)
				.accessibilityLabel(
					"第 \(nano.mixPage + 1) 组，共 \(nano.mixes.count) 组"
				)
				.position(x: 144, y: 274).allowsHitTesting(
					false)
			}
			if let error = vm.playbackError {
				Text(error).font(.footnote).foregroundStyle(
					.red
				).lineLimit(2)
					.frame(
						maxHeight: .infinity,
						alignment: .bottom
					).padding(.bottom, 36)
			}
			Button {
				nano.open(.mixes)
			} label: {
				Image(systemName: "list.bullet.circle.fill")
					.font(.system(size: 25)).frame(
						width: 46, height: 46
					).contentShape(Rectangle())
			}
			.buttonStyle(NanoPanelButton()).position(x: 265, y: 265)
			.accessibilityIdentifier("nano.mixList")
			.accessibilityLabel("选择模拟混曲")
		}
		.task(id: vm.libraryRevision) {
			nano.prepareMixes(nano.geniusCategory, player: vm)
		}
	}

	private func cover(_ mix: TrackGroup) -> some View
	{
		let tracks = mix.indices.lazy.filter {
			vm.songs.indices.contains($0) && vm.songs[$0].canMix
		}
		let songs = Array(tracks.prefix(4).map { vm.songs[$0] })
		let subtitle =
			nano.geniusCategory == .artists
			? songs.map(\.album) : songs.map(\.artist)
		let names = subtitle.reduce(into: [String]()) {
			if !$0.contains($1) {
				$0.append($1)
			}
		}
		return ZStack {
			Grid(horizontalSpacing: 2, verticalSpacing: 2) {
				ForEach(0 ..< 2, id: \.self) { row in
					GridRow {
						ForEach(0 ..< 2, id: \.self) {
							column in
							let index =
								row * 2 + column
							TrackArtwork(
								song: songs
									.isEmpty
									? nil
									: songs[
										index
											% songs
											.count
									],
								size: 143)
						}
					}
				}
			}
			.overlay(
				Color.black.opacity(0.41).allowsHitTesting(
					false)
			)
			.nanoHomeHold()
			VStack(spacing: 0) {
				Text(mix.name + " 混曲").font(
					.system(size: 22, weight: .bold))
				Text(names.joined(separator: "、")).font(
					.system(size: 19))
			}
			.lineLimit(1).shadow(color: .black, radius: 1.5, y: 1)
			.padding(8).frame(maxHeight: .infinity, alignment: .top)
			Button {
				nano.mix(mix, player: vm)
			} label: {
				Image(systemName: "play.circle")
					.font(.system(size: 66, weight: .thin))
					.shadow(color: .black, radius: 3)
					.frame(width: 90, height: 90)
					.contentShape(Rectangle())
			}
			.buttonStyle(NanoPanelButton()).accessibilityLabel(
				"播放 \(mix.name) 模拟混曲"
			)
			.accessibilityIdentifier("nano.mix.\(mix.name)")
		}
	}
}

struct NanoMixList: View {
	@EnvironmentObject private var vm: MusicPlayerViewModel
	@EnvironmentObject private var nano: NanoState
	var body: some View {
		VStack(spacing: 0) {
			HStack(spacing: 4) {
				ForEach(
					[
						MusicCategory.artists, .albums,
						.genres
					], id: \.self
				) { choice in
					Button {
						nano.prepareMixes(
							choice, player: vm)
					} label: {
						Text(choice.rawValue).font(
							.system(
								size: 17,
								weight: .bold)
						).foregroundStyle(.white)
							.frame(
								maxWidth:
									.infinity,
								minHeight: 37
							)
							.background(
								NanoGlass(
									tint:
										nano
										.geniusCategory
										== choice
										? .blue
										: .gray
								))
					}.buttonStyle(NanoPanelButton())
						.accessibilityIdentifier(
							"nano.mixCategory.\(choice.rawValue)"
						)
				}
			}.padding(6).background(NanoSilverBar())
			if nano.mixes.isEmpty {
				NanoEmpty(message: "没有可混曲的歌曲")
			} else {
				ScrollView {
					LazyVStack(spacing: 0) {
						Color.clear.frame(height: 0).id(
							"nano.top")
						ForEach(
							nano.mixes.indices,
							id: \.self
						) { index in
							let group = nano.mixes[
								index]
							NanoRow(
								title: group
									.name,
								subtitle:
									"模拟混曲",
								icon: "atom"
							) {
								nano.mixPage =
									index
								nano.back()
							}
							.accessibilityIdentifier(
								"nano.mixChoice.\(group.name)"
							)
						}
					}
				}
			}
		}
	}
}
