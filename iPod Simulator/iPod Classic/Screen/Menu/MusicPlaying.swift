import SwiftUI

struct MusicPlaying: View {
	@ObservedObject var vm: MusicPlayerViewModel
	@EnvironmentObject private var menu: MenuCase

	var body: some View {
		if let song = vm.current_song, !vm.preparing {
			VStack(spacing: 0) {
				HStack(spacing: 6) {
					Text(
						"\(vm.queue.cursor + 1) / \(vm.queue.group.indices.count)"
					)
					Spacer()
					Text(menu.label(menu.layer.rawValue))
						.foregroundStyle(
							menu.layer == .info
								? Color
									.secondary
								: Color.blue
						)
						.accessibilityIdentifier(
							"classic.layer")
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
				.font(.system(size: 12, weight: .medium))
				.foregroundStyle(.secondary)
				.frame(height: 23)
				if menu.layer == .details {
					details(song)
				} else {
					HStack(spacing: 13) {
						cover(song)
						VStack(
							alignment: .leading,
							spacing: 6
						) {
							MarqueeText(
								text: song.name
							)
							.id(song.id)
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
							if !song.album.isEmpty {
								Text(song.album)
							}
						}
						.font(.system(size: 14))
						.lineLimit(1)
						.frame(
							maxWidth: .infinity,
							alignment: .leading)
					}.frame(height: 122)
					controls.frame(height: 39)
				}
			}
			.padding(.horizontal, 12)
			.padding(.vertical, 4)
			.frame(width: 288, height: 192)
		} else {
			ClassicEmpty()
		}
	}

	private func cover(_ song: Song) -> some View
	{
		let artwork = TrackArtwork(song: song, size: 98)
		return VStack(spacing: 0) {
			artwork.overlay(
				Rectangle().stroke(
					.black.opacity(0.18), lineWidth: 0.5)
			)
			.shadow(color: .black.opacity(0.25), radius: 2, y: 2)
			artwork.scaleEffect(y: -1)
				.frame(height: 14, alignment: .top).clipped()
				.mask(
					LinearGradient(
						colors: [
							.white.opacity(0.27),
							.clear
						], startPoint: .top,
						endPoint: .bottom))
		}
		.rotation3DEffect(.degrees(16), axis: (x: 0, y: 1, z: 0))
	}

	@ViewBuilder private var controls: some View {
		switch menu.layer {
		case .volume:
			if vm.source == .appleMusic {
				SystemMusicVolume()
			} else {
				HStack {
					Image(systemName: "speaker.fill")
					bar(
						value: Double(
							vm.current_volume),
						thumb: true)
					Text(
						"\(Int((vm.current_volume * 100).rounded()))%"
					)
					.accessibilityIdentifier(
						"classic.volume")
				}.font(.system(size: 12).monospacedDigit())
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
			HStack(spacing: 6) {
				Text(playbackTime(vm.current_time))
					.accessibilityIdentifier(
						"classic.elapsed")
				bar(
					value: vm.current_time
						/ max(vm.duration, 0.001),
					thumb: menu.layer == .seek)
				Text(
					"−"
						+ playbackTime(
							max(
								0,
								vm.duration
									- vm
									.current_time
							)))
			}.font(.system(size: 12).monospacedDigit())
		}
	}

	private func bar(value: Double, thumb: Bool) -> some View
	{
		let fraction = value.isFinite ? min(1, max(0, value)) : 0
		return GeometryReader { geometry in
		  ZStack(alignment: .leading) {
		    Capsule().fill(Color(white: 0.87).gradient)
		    Capsule().fill(Color.blue.gradient).frame(width: fraction * geometry.size.width)
		    if thumb {
		      RoundedRectangle(cornerRadius: 3).fill(.white)
		        .overlay(RoundedRectangle(cornerRadius: 3).stroke(.blue, lineWidth: 1.5))
		        .frame(width: 8, height: 16)
		        .offset(x: fraction * max(0, geometry.size.width - 8))
		    }
		  }
		  .frame(height: 10)
		}
		.frame(height: 10)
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
		.frame(height: 161)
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
