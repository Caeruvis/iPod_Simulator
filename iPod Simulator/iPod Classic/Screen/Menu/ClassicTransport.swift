import SwiftUI

struct ClassicTransport: View {
	@EnvironmentObject private var menu: MenuCase
	@ObservedObject var vm: MusicPlayerViewModel
	let layer: PlaybackLayer

	@ViewBuilder var body: some View {
		switch layer {
		case .volume:
			if vm.source == .appleMusic {
				SystemMusicVolume().frame(width: 282)
			} else {
				HStack(spacing: 11) {
					Image(systemName: "speaker.fill")
					meter(
						value: CGFloat(
							vm.current_volume),
						width: 205)
					Image(systemName: "speaker.wave.3.fill")
				}
				.font(.system(size: 16, weight: .bold))
				.foregroundStyle(Color(white: 0.22))
				.accessibilityElement(children: .ignore)
				.accessibilityLabel(
					"\(Int((vm.current_volume * 100).rounded()))%"
				)
				.accessibilityIdentifier("classic.volume")
			}
		case .shuffle:
			HStack(spacing: 0) {
				ForEach(ShuffleSetting.allCases, id: \.self) {
					mode in
					let active = mode == vm.shuffleSetting
					Text(menu.label(mode.title))
						.font(
							.system(
								size: 14,
								weight: .bold)
						)
						.foregroundStyle(
							active ? .white : .black
						)
						.frame(width: 82, height: 24)
						.background(
							active ? blue : silver
						)
						.overlay(
							Rectangle()
								.strokeBorder(
									.black
										.opacity(
											0.18
										),
									lineWidth:
										0.6
								))
				}
			}
			.clipShape(RoundedRectangle(cornerRadius: 5))
			.overlay(
				RoundedRectangle(cornerRadius: 5).strokeBorder(
					.black.opacity(0.34), lineWidth: 0.8)
			)
			.accessibilityElement(children: .ignore)
			.accessibilityLabel(menu.label(vm.shuffleSetting.title))
			.accessibilityIdentifier("classic.shuffle")
		case .rating:
			HStack(spacing: 12) {
				ForEach(1 ... 5, id: \.self) { position in
					ZStack {
						if position <= vm.currentRating {
							Image(
								systemName:
									"star.fill"
							).font(
								.system(
									size: 24
								))
						} else {
							Circle().frame(
								width: 6,
								height: 6)
						}
					}.frame(width: 26, height: 28)
				}
			}
			.foregroundStyle(Color(white: 0.28))
			.accessibilityElement(children: .ignore)
			.accessibilityLabel("\(vm.currentRating) / 5")
			.accessibilityIdentifier("classic.rating")
		default:
			HStack(spacing: 9) {
				Text(playbackTime(vm.current_time))
					.frame(width: 45, alignment: .trailing)
					.accessibilityIdentifier(
						"classic.elapsed")
				meter(value: fraction, width: 204)
				Text(
					"-"
						+ playbackTime(
							vm.duration
								- vm
								.current_time)
				)
				.frame(width: 45, alignment: .leading)
				.accessibilityIdentifier("classic.remaining")
			}
			.font(
				.system(size: 13, weight: .semibold)
					.monospacedDigit()
			)
			.lineLimit(1).minimumScaleFactor(0.68)
		}
	}

	private var fraction: CGFloat {
		guard vm.duration > 0, vm.current_time.isFinite else {
			return 0
		}
		return CGFloat(vm.current_time / vm.duration).clamped(
			to: 0 ... 1)
	}

	private var silver: LinearGradient {
		LinearGradient(
			colors: [
				Color(white: 0.84), .white, Color(white: 0.88)
			],
			startPoint: .top, endPoint: .bottom)
	}
	private var blue: LinearGradient {
		LinearGradient(
			stops: [
				.init(
					color: Color(
						red: 0.38, green: 0.67,
						blue: 0.99), location: 0),
				.init(
					color: Color(
						red: 0.49, green: 0.74, blue: 1),
					location: 0.49),
				.init(
					color: Color(
						red: 0.11, green: 0.51,
						blue: 0.97), location: 0.5),
				.init(
					color: Color(
						red: 0.36, green: 0.68, blue: 1),
					location: 1)
			], startPoint: .top, endPoint: .bottom)
	}

	private func meter(value: CGFloat, width: CGFloat) -> some View
	{
		ZStack(alignment: .leading) {
			silver
			if layer == .seek {
				Rectangle().fill(blue).frame(
					width: 13, height: 13
				)
				.overlay(
					Rectangle().strokeBorder(
						.blue, lineWidth: 1)
				)
				.rotationEffect(.degrees(45)).shadow(
					color: .black.opacity(0.23), radius: 1,
					y: 1
				)
				.offset(x: (width - 13) * value)
			} else {
				blue.frame(width: width * value)
			}
		}
		.frame(width: width, height: 14)
		.overlay(
			Rectangle().strokeBorder(
				.black.opacity(0.11), lineWidth: 0.8)
		)
		.background(alignment: .topLeading) {
			blue.frame(
				width: layer == .seek ? 0 : width * value,
				height: 12
			)
			.mask(
				LinearGradient(
					colors: [.white.opacity(0.20), .clear],
					startPoint: .top, endPoint: .bottom)
			)
			.offset(y: 14)
		}
	}
}
