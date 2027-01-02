import SwiftUI

/// The LCD, jacket and transport use the original Classic point sizes.
struct MusicPlaying: View {
	@ObservedObject var vm: MusicPlayerViewModel
	@EnvironmentObject private var menu: MenuCase
	let layer: PlaybackLayer

	var body: some View {
		VStack(spacing: 0) {
			TopBarView(
				current_menu_title: menu.title(
					for: .now_playing))
			content
		}
		.frame(width: 288, height: 216)
		.clipped()
		// Don't let the invisible part of a reflection or marquee extend over the wheel.
		.contentShape(.accessibility, Rectangle())
		.accessibilityElement(children: .contain)
		.accessibilityIdentifier("classic.display")
	}

	@ViewBuilder private var content: some View {
		if let song = vm.current_song, !vm.preparing {
			switch layer {
			case .details:
				details(song).padding(.horizontal, 14).frame(
					width: 288, height: 192)
			case .lyrics:
				lyrics(song)
			default:
				LazyVStack(spacing: 10) {
					modes
					HStack(spacing: 10) {
						ClassicArtwork(
							song: song, size: 100,
							presentation: .jacket
						)
						.rotation3DEffect(
							.degrees(15),
							axis: (x: 0, y: 1, z: 0)
						)
						metadata(song)
							.scaleEffect(0.9)
							.frame(
								width: 140,
								height: 83)
					}
					ClassicTransport(vm: vm, layer: layer)
						.frame(width: 250, height: 20)
				}
				.frame(width: 250)
				.padding()
			}
		} else {
			ClassicEmpty()
		}
	}

	private var modes: some View {
		// Keep the artwork and meter still when both mode icons are off.
		let repeatIcon = vm.repeatMode == .one ? "repeat.1" : "repeat"
		return Image(systemName: "repeat")
			.hidden()
			.frame(maxWidth: .infinity)
			.overlay(alignment: .trailing) {
				HStack(spacing: 8) {
					if vm.shuffleEnabled {
						Image(systemName: "shuffle")
					}
					if vm.repeatMode != .off {
						Image(systemName: repeatIcon)
					}
				}
			}
			.font(.caption)
			.foregroundStyle(.gray)
			.accessibilityElement(children: .ignore)
			.accessibilityLabel(menu.label(layer.rawValue))
			.accessibilityValue(
				"\(vm.queue.cursor + 1) / \(vm.queue.group.indices.count)"
			)
			.accessibilityIdentifier("classic.layer")
	}

	private func metadata(_ song: Song) -> some View
	{
		VStack(alignment: .leading, spacing: 0) {
			MarqueeText(
				text: song.name,
				font: .iPod(16, weight: .bold),
				height: 20, behavior: .overflowAfterPause
			)
			.foregroundStyle(.black)
			.contentShape(.accessibility, Rectangle())
			.accessibilityElement(children: .ignore)
			.accessibilityLabel(song.name)
			.accessibilityIdentifier("classic.track")
			Text(song.artist).accessibilityIdentifier(
				"classic.artist"
			)
			.frame(height: 18)
			Text(song.album).accessibilityIdentifier(
				"classic.album"
			)
			.frame(height: 18)
			HStack(spacing: 2) {
				ForEach(0 ..< vm.currentRating, id: \.self) {
					_ in
					Image(systemName: "star.fill").font(
						.system(size: 12))
				}
			}
			.frame(height: 18)
			.foregroundStyle(Color(white: 0.36))
			.accessibilityHidden(true)
			Text(
				menu.english
					? "\(vm.queue.cursor + 1) of \(vm.queue.group.indices.count)"
					: "\(vm.queue.cursor + 1) / \(vm.queue.group.indices.count)"
			)
			.frame(height: 18)
			.accessibilityIdentifier("classic.position")
		}
		.frame(width: 154, alignment: .leading)
		.font(.iPod(13.5, weight: .medium))
		.foregroundStyle(Color(white: 0.17))
		.lineLimit(1)
		.id(vm.playbackEntry)
	}

	private func lyrics(_ song: Song) -> some View
	{
		ScrollViewReader { proxy in
			ScrollView {
				LazyVStack(alignment: .leading, spacing: 5) {
					ForEach(song.lyrics.indices, id: \.self)
					{ line in
						Text(song.lyrics[line]).frame(
							maxWidth: .infinity,
							alignment: .leading
						).id(line)
					}
				}.padding(10)
			}
			.onChange(of: menu.lyricLine, initial: true) {
				_, line in proxy.scrollTo(line, anchor: .top)
			}
		}
		.font(.iPod(13.5))
		.accessibilityElement(children: .contain)
		.accessibilityValue(
			"\(menu.lyricLine + 1) / \(song.lyrics.count)"
		)
		.accessibilityLabel(menu.label(layer.rawValue))
		.accessibilityIdentifier("classic.layer")
	}

	private func details(_ song: Song) -> some View
	{
		VStack(spacing: 8) {
			Text(song.name).font(.iPod(17, weight: .semibold))
				.lineLimit(1)
			detail("艺人", song.artist)
			detail("专辑", song.album)
			detail("作曲者", song.composer)
			detail("类型", song.genre)
			detail(
				menu.english ? "Source" : "来源",
				menu.label(vm.source.rawValue))
		}
		.font(.iPod(14))
		.accessibilityElement(children: .contain)
		.accessibilityLabel(menu.label(layer.rawValue))
		.accessibilityIdentifier("classic.layer")
	}

	private func detail(_ label: String, _ value: String) -> some View
	{
		HStack {
			Text(menu.label(label)).foregroundStyle(.secondary)
			Spacer()
			Text(value.isEmpty ? "—" : value)
		}.lineLimit(1)
	}
}

func playbackTime(_ seconds: TimeInterval, padMinutes: Bool = false) -> String
{
	let value = Int(
		seconds.isFinite ? max(0, min(seconds, 999_999_999)) : 0)
	return String(
		format: padMinutes ? "%02d:%02d" : "%d:%02d", value / 60,
		value % 60)
}
