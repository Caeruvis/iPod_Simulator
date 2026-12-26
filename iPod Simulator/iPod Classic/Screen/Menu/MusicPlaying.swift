import SwiftUI

struct MusicPlaying: View {
	@ObservedObject var vm: MusicPlayerViewModel
	@EnvironmentObject private var menu: MenuCase
	let layer: PlaybackLayer

	var body: some View {
		if let song = vm.current_song, !vm.preparing {
			VStack(spacing: 10) {
				HStack {
					Spacer()
					if layer != .info {
						Text(menu.label(layer.rawValue))
					}
					if vm.shuffleEnabled {
						Image(systemName: "shuffle")
					}
					if vm.repeatMode != .off {
						Image(
							systemName: vm
								.repeatMode
								== .one
								? "repeat.1"
								: "repeat")
					}
				}
				.frame(height: 14)
				.font(.caption)
				.foregroundColor(.gray)
				.accessibilityElement(children: .ignore)
				.accessibilityLabel(menu.label(layer.rawValue))
				.accessibilityValue(
					"\(vm.queue.cursor + 1) / \(vm.queue.group.indices.count)"
				)
				.accessibilityIdentifier("classic.layer")

				if layer == .details {
					details(song)
				} else {
					HStack(spacing: 10) {
						cover(song)
						VStack(
							alignment: .leading,
							spacing: 6
						) {
							MarqueeText(
								text: song.name
							)
							.id(song.id)
							.foregroundStyle(.black)
							.accessibilityElement(
								children:
									.ignore
							)
							.accessibilityLabel(
								song.name
							)
							.accessibilityIdentifier(
								"classic.track")
							Text(song.artist)
							Text(song.album)
						}
						.font(.subheadline)
						.foregroundColor(.gray)
						.lineLimit(1)
						.frame(
							maxWidth: .infinity,
							alignment: .leading)
					}
					controls.frame(width: 250, height: 20)
				}
			}
			.frame(width: 250)
			.padding()
			.frame(width: 288, height: 192)
		} else {
			ClassicEmpty()
		}
	}

	@ViewBuilder private func artwork(_ song: Song) -> some View
	{
		if song.hasArtwork {
			TrackArtwork(song: song, size: 100)
		} else {
			Image(systemName: "music.note").resizable()
				.frame(width: 100, height: 100)
				.foregroundStyle(.gray.opacity(0.5))
		}
	}

	private func cover(_ song: Song) -> some View
	{
		ZStack {
			artwork(song)
			artwork(song)
				.scaleEffect(y: -1)
				.mask(
					LinearGradient(
						colors: [
							.white.opacity(0.3),
							.white.opacity(0.1)
						]
							+ Array(
								repeating: Color
									.clear,
								count: 8),
						startPoint: .top,
						endPoint: .bottom)
				)
				.offset(y: 100)
		}
		.rotation3DEffect(
			.degrees(song.hasArtwork ? 15 : 30),
			axis: (x: 0, y: 1, z: 0))
	}

	@ViewBuilder private var controls: some View {
		switch layer {
		case .volume:
			if vm.source == .appleMusic {
				SystemMusicVolume()
			} else {
				ZStack(alignment: .leading) {
					RoundedRectangle(cornerRadius: 5).fill(
						.gray.opacity(0.3))
					RoundedRectangle(cornerRadius: 5).fill(
						.blue
					)
					.frame(
						width: 250
							* CGFloat(
								vm
									.current_volume
							))
				}
				.frame(width: 250, height: 8)
				.accessibilityElement(children: .ignore)
				.accessibilityLabel(
					"\(Int((vm.current_volume * 100).rounded()))%"
				)
				.accessibilityIdentifier("classic.volume")
			}
		case .rating:
			HStack {
				ForEach(1 ... 5, id: \.self) { number in
					Image(
						systemName: number
							<= vm.currentRating
							? "star.fill" : "star"
					)
					.foregroundStyle(.blue)
				}
			}
			.accessibilityElement(children: .ignore)
			.accessibilityLabel("\(vm.currentRating) / 5")
			.accessibilityIdentifier("classic.rating")
		default:
			HStack(spacing: 8) {
				Text(time(vm.current_time))
					.frame(width: 40)
					.accessibilityIdentifier(
						"classic.elapsed")
				progress
				Text("-" + time(vm.duration - vm.current_time))
					.frame(width: 40, alignment: .trailing)
			}
			.font(.caption.monospacedDigit())
			.lineLimit(1).minimumScaleFactor(0.7)
			.foregroundColor(.gray)
			.offset(y: 10)
		}
	}

	private var progress: some View {
		let value = vm.current_time / max(vm.duration, 0.001)
		let fraction = value.isFinite ? min(1, max(0, value)) : 0
		let pale = Color(red: 0.7, green: 0.85, blue: 1)
		return ZStack(alignment: .leading) {
			LinearGradient(
				colors: [
					.gray.opacity(0.3), .white,
					.gray.opacity(0.3)
				],
				startPoint: .top, endPoint: .bottom)
			LinearGradient(
				colors: [pale, .blue, pale], startPoint: .top,
				endPoint: .bottom
			)
			.frame(width: fraction * 150)
			if layer == .seek {
				RoundedRectangle(cornerRadius: 3).fill(.white)
					.overlay(
						RoundedRectangle(
							cornerRadius: 3
						).stroke(.blue, lineWidth: 1.5)
					)
					.frame(width: 8, height: 16)
					.offset(x: fraction * 142)
			}
		}
		.frame(width: 150, height: 10)
	}

	private func time(_ seconds: TimeInterval) -> String
	{
		let value = Int(
			seconds.isFinite ? max(0, min(seconds, 999_999_999)) : 0
		)
		return String(format: "%02d:%02d", value / 60, value % 60)
	}

	private func details(_ song: Song) -> some View
	{
		VStack(spacing: 5) {
			Text(song.name).font(.headline).lineLimit(1)
			detail("艺人", song.artist)
			detail("专辑", song.album)
			detail("作曲者", song.composer)
			detail("类型", song.genre)
			detail(
				menu.english ? "Source" : "来源",
				menu.label(vm.source.rawValue))
			Text(menu.english ? "Lyrics unavailable" : "暂无可显示的歌词")
				.foregroundStyle(.secondary)
		}
		.font(.system(size: 12))
		.frame(height: 130)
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

func playbackTime(_ seconds: TimeInterval) -> String
{
	let value = Int(
		seconds.isFinite ? max(0, min(seconds, 999_999_999)) : 0)
	return String(format: "%d:%02d", value / 60, value % 60)
}
