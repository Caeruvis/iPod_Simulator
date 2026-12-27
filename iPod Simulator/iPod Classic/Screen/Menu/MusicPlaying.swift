import SwiftUI

/// Native 320 × 240 coordinates from the Classic user guide, pp. 24–26.
/// Scale once into the existing 288 × 216 LCD. The transport replaces only
/// the bottom row, so pressing Select never moves the jacket or the metadata.
struct MusicPlaying: View {
	@ObservedObject var vm: MusicPlayerViewModel
	@EnvironmentObject private var menu: MenuCase
	@StateObject private var battery = BatteryMonitor()
	let layer: PlaybackLayer

	var body: some View {
		ZStack(alignment: .topLeading) {
			Color.white
			header
			if let song = vm.current_song, !vm.preparing {
				if layer == .details {
					details(song).frame(
						width: 288, height: 200
					).offset(x: 16, y: 30)
				} else if layer == .lyrics {
					lyrics(song).offset(y: 21)
				} else {
					ClassicJacket(song: song)
						.frame(
							width: 135, height: 168,
							alignment: .top
						)
						.offset(x: 10, y: 35)
					metadata(song).offset(x: 159, y: 57)
					modes.offset(x: 260, y: 22)
					ClassicTransport(vm: vm, layer: layer)
						.frame(width: 320, height: 38)
						.offset(y: 194)
				}
			} else {
				ClassicEmpty().frame(width: 320, height: 220)
					.offset(y: 20)
			}
		}
		.frame(width: 320, height: 240)
		.clipped()
		.accessibilityElement(children: .contain)
		.accessibilityIdentifier("classic.display")
		.scaleEffect(0.9)
		.frame(width: 288, height: 216)
	}

	private var header: some View {
		HStack(spacing: 6) {
			Text(menu.label("正在播放"))
				.font(.system(size: 13, weight: .bold))
				.accessibilityIdentifier("classic.title")
			Spacer()
			Image(
				systemName: vm.is_playing
					? "play.fill" : "pause.fill"
			)
			.font(.system(size: 13, weight: .bold))
			.foregroundStyle(
				LinearGradient(
					colors: [.cyan, .blue, .cyan],
					startPoint: .top, endPoint: .bottom)
			)
			.shadow(color: .black.opacity(0.4), radius: 0.5, y: 0.6)
			.accessibilityLabel(
				menu.label(vm.is_playing ? "正在播放" : "已暂停")
			)
			.accessibilityIdentifier("classic.playbackStatus")
			BatteryIcon(
				monitor: battery,
				level: CGFloat(battery.battery_level),
				is_low_power_mode: battery.is_low_power_mode
			)
			.scaleEffect(0.8).frame(width: 23)
		}
		.padding(.leading, 9).padding(.trailing, 6)
		.frame(width: 320, height: 20)
		.background(
			LinearGradient(
				colors: [
					.white, Color(white: 0.90),
					Color(white: 0.71)
				],
				startPoint: .top, endPoint: .bottom)
		)
		.overlay(alignment: .bottom) {
			Color(white: 0.37).frame(height: 1)
		}
	}

	private var modes: some View {
		HStack(spacing: 5) {
			if vm.shuffleEnabled {
				Image(systemName: "shuffle")
			}
			if vm.repeatMode != .off {
				Image(
					systemName: vm.repeatMode == .one
						? "repeat.1" : "repeat")
			}
		}
		.font(.system(size: 15, weight: .bold))
		.foregroundStyle(Color(white: 0.17))
		.frame(width: 52, height: 17, alignment: .trailing)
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
				font: .system(size: 16, weight: .bold),
				height: 20, behavior: .overflowAfterPause
			)
			.foregroundStyle(.black)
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
		.font(.system(size: 13.5, weight: .medium))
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
		.font(.system(size: 15)).frame(width: 320, height: 218)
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
			Text(song.name).font(.headline).lineLimit(1)
			detail("艺人", song.artist)
			detail("专辑", song.album)
			detail("作曲者", song.composer)
			detail("类型", song.genre)
			detail(
				menu.english ? "Source" : "来源",
				menu.label(vm.source.rawValue))
		}
		.font(.system(size: 14))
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

private struct ClassicJacket: View {
	let song: Song

	var body: some View {
		VStack(spacing: 0) {
			artwork
			artwork.scaleEffect(y: -1)
				.mask(
					LinearGradient(
						stops: [
							.init(
								color: .white
									.opacity(
										0.30
									),
								location: 0),
							.init(
								color: .clear,
								location: 0.28)
						], startPoint: .top,
						endPoint: .bottom))
		}
		.frame(width: 135, height: 168, alignment: .top)
		.clipped()
		.projectionEffect(projection)
		.id(song.id)
		.accessibilityHidden(true)
	}

	// Both edges share the same vanishing point, including the reflection.
	private var projection: ProjectionTransform {
		var transform = CATransform3DIdentity
		transform.m11 = 1.17
		transform.m12 = 0.082
		transform.m14 = 0.17 / 135
		return ProjectionTransform(transform)
	}

	@ViewBuilder private var artwork: some View {
		if song.hasArtwork {
			TrackArtwork(song: song, size: 135).frame(
				width: 135, height: 130
			).clipped()
		} else {
			LinearGradient(
				colors: [
					Color(
						red: 0.37, green: 0.79,
						blue: 0.98),
					Color(
						red: 0.18, green: 0.52,
						blue: 0.94)
				],
				startPoint: .top, endPoint: .bottom
			)
			.overlay {
				Image(systemName: "music.note").resizable()
					.scaledToFit()
					.frame(width: 88, height: 94)
					.foregroundStyle(.white.opacity(0.95))
					.shadow(
						color: .black.opacity(0.23),
						radius: 2, y: 3)
			}
			.frame(width: 135, height: 130)
		}
	}
}

func playbackTime(_ seconds: TimeInterval) -> String
{
	let value = Int(
		seconds.isFinite ? max(0, min(seconds, 999_999_999)) : 0)
	return String(format: "%d:%02d", value / 60, value % 60)
}
