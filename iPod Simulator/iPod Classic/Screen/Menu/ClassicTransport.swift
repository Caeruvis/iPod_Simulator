import SwiftUI

struct ClassicTransport: View {
	@EnvironmentObject private var menu: MenuCase
	@ObservedObject var vm: MusicPlayerViewModel
	let layer: PlaybackLayer

	@ViewBuilder var body: some View {
		switch layer {
		case .volume:
			volume.offset(y: 10)
		case .shuffle:
			shuffle.offset(y: 8)
		case .rating:
			rating.offset(y: 8)
		default:
			progress.offset(y: 10)
		}
	}

	private var shuffle: some View {
		let shape = RoundedRectangle(cornerRadius: 5)
		return HStack(spacing: 0) {
			ForEach(ShuffleSetting.allCases, id: \.self) { mode in
				let active = mode == vm.shuffleSetting
				let fill =
					active
					? ClassicMeter.blue
					: ClassicMeter.silver
				Text(menu.label(mode.title))
					.font(.system(size: 14, weight: .bold))
					.foregroundStyle(
						active ? .white : .black
					)
					.frame(width: 82, height: 24)
					.background(fill)
					.overlay(
						Rectangle().strokeBorder(
							.black.opacity(0.18),
							lineWidth: 0.6))
			}
		}
		.clipShape(shape)
		.overlay(
			shape.strokeBorder(.black.opacity(0.34), lineWidth: 0.8)
		)
		.accessibilityElement(children: .ignore)
		.accessibilityLabel(menu.label(vm.shuffleSetting.title))
		.accessibilityIdentifier("classic.shuffle")
	}

	private var rating: some View {
		HStack(spacing: 12) {
			ForEach(1 ... 5, id: \.self) { position in
				Group {
					if position <= vm.currentRating {
						Image(systemName: "star.fill")
					} else {
						Circle().frame(
							width: 6, height: 6)
					}
				}
				.frame(width: 26, height: 28)
			}
		}
		.font(.system(size: 24))
		.foregroundStyle(Color(white: 0.28))
		.accessibilityElement(children: .ignore)
		.accessibilityLabel("\(vm.currentRating) / 5")
		.accessibilityIdentifier("classic.rating")
	}

	private var progress: some View {
		let elapsed = playbackTime(vm.current_time, padMinutes: true)
		let remaining = playbackTime(
			vm.duration - vm.current_time, padMinutes: true)
		return HStack(spacing: 8) {
			Text(elapsed).frame(width: 40)
				.accessibilityIdentifier("classic.elapsed")
			ClassicMeter(value: fraction, seeking: layer == .seek)
				.accessibilityElement(children: .ignore)
				.accessibilityLabel(menu.label("进度"))
				.accessibilityValue(percent(fraction))
				.accessibilityIdentifier("classic.progress")
			Text("-" + remaining).frame(
				width: 40, alignment: .trailing
			)
			.accessibilityIdentifier("classic.remaining")
		}
		.font(.caption.monospacedDigit())
		.foregroundStyle(.gray)
		.lineLimit(1).minimumScaleFactor(0.65)
	}

	private var fraction: CGFloat {
		guard vm.duration.isFinite, vm.duration > 0,
			vm.current_time.isFinite
		else {
			return 0
		}
		return CGFloat(vm.current_time / vm.duration).clamped(
			to: 0 ... 1)
	}

	private func percent(_ value: CGFloat) -> String
	{
		"\(Int((value * 100).rounded()))%"
	}

	@ViewBuilder private var volume: some View {
		if vm.source == .appleMusic {
			systemVolume
		} else {
			let level = CGFloat(vm.current_volume)
			volumeRow {
				ClassicMeter(value: level)
					.accessibilityElement(children: .ignore)
					.accessibilityLabel(percent(level))
					.accessibilityIdentifier(
						"classic.volume")
			}
		}
	}

	private var outputLabel: String {
		menu.english ? "Apple Music volume" : "Apple Music 系统音量"
	}

	private func volumeRow<Bar: View>(@ViewBuilder bar: () -> Bar)
		-> some View
	{
		HStack(spacing: 8) {
			Image(systemName: "speaker.fill").frame(width: 40)
				.accessibilityHidden(true)
			bar()
			Image(systemName: "speaker.wave.3.fill").frame(
				width: 40
			)
			.accessibilityHidden(true)
		}
		.font(.caption)
		.foregroundStyle(.gray)
	}

	#if targetEnvironment(macCatalyst) || targetEnvironment(simulator)
		private var systemVolume: some View {
			TimelineView(.periodic(from: .now, by: 0.1)) { _ in
				if let level = vm.systemVolume.level,
					level.isFinite {
					output(
						CGFloat(level).clamped(
							to: 0 ... 1))
				} else {
					let text =
						menu.english
						? "Fixed output"
						: "此输出设备不支持调节音量"
					Image(systemName: "speaker.slash")
						.foregroundStyle(.gray)
						.accessibilityLabel(text)
				}
			}
		}

		private func output(_ level: CGFloat) -> some View
		{
			volumeRow {
				ClassicMeter(value: level)
					.frame(height: 26)
					.contentShape(Rectangle())
					.gesture(drag)
					.accessibilityElement(children: .ignore)
					.accessibilityLabel(outputLabel)
					.accessibilityValue(percent(level))
					.accessibilityIdentifier("music.output")
					.accessibilityAdjustableAction(adjust)
			}
		}

		private var drag: some Gesture {
			DragGesture(minimumDistance: 0).onChanged { change in
				let ratio =
					change.location.x / ClassicMeter.width
				vm.systemVolume.setLevel(
					Float(ratio.clamped(to: 0 ... 1)))
			}
		}

		private func adjust(
			_ direction: AccessibilityAdjustmentDirection
		)
		{
			switch direction {
			case .increment:
				menu.handle(.rotate(1), player: vm)
			case .decrement:
				menu.handle(.rotate(-1), player: vm)
			@unknown default:
				break
			}
		}
	#else
		@ViewBuilder private var systemVolume: some View {
			if let output = vm.systemVolume as? DeviceOutputVolume {
				volumeRow {
					SystemVolumeSlider(
						output: output,
						style: ClassicMeter.style
					)
					.frame(
						width: ClassicMeter.width,
						height: 26
					)
					.offset(y: 1)
					.accessibilityLabel(outputLabel)
					.accessibilityIdentifier("music.output")
				}
			}
		}
	#endif
}

/// Playback progress and volume use the original 150 × 10 rectangular gradient.
private struct ClassicMeter: View {
	static let width: CGFloat = 150
	static let height: CGFloat = 10
	let value: CGFloat
	var seeking = false

	static var silver: LinearGradient {
		LinearGradient(
			colors: [
				.gray.opacity(0.3), .white, .gray.opacity(0.3)
			], startPoint: .top, endPoint: .bottom)
	}

	static var blue: LinearGradient {
		let edge = Color(red: 0.7, green: 0.85, blue: 1)
		return LinearGradient(
			colors: [edge, .blue, edge], startPoint: .top,
			endPoint: .bottom)
	}

	var body: some View {
		ZStack(alignment: .leading) {
			Self.silver
			if seeking {
				Rectangle().fill(Self.blue)
					.frame(width: 10, height: 10)
					.overlay(
						Rectangle().strokeBorder(
							.blue, lineWidth: 0.8)
					)
					.rotationEffect(.degrees(45))
					.offset(x: (Self.width - 10) * value)
			} else {
				Self.blue.frame(width: Self.width * value)
			}
		}
		.frame(width: Self.width, height: Self.height)
		.offset(y: 1)
	}
}

#if !targetEnvironment(macCatalyst) && !targetEnvironment(simulator)
	import MediaPlayer

	extension ClassicMeter {
		// Keep MPVolumeView in charge of touch, hardware keys and route changes.
		// Only replace its stretchable track images and the round thumb.
		static func style(_ view: MPVolumeView)
		{
			func image(_ paint: LinearGradient) -> UIImage?
			{
				let renderer = ImageRenderer(
					content: paint.frame(
						width: 3, height: height))
				renderer.scale =
					view.traitCollection.displayScale
				return renderer.uiImage?.resizableImage(
					withCapInsets: .zero,
					resizingMode: .stretch)
			}
			let minimum = image(blue)
			let maximum = image(silver)
			let thumb = UIGraphicsImageRenderer(
				size: CGSize(width: 1, height: height)
			).image { _ in }
			for state: UIControl.State in [.normal, .highlighted] {
				view.setMinimumVolumeSliderImage(
					minimum, for: state)
				view.setMaximumVolumeSliderImage(
					maximum, for: state)
				view.setVolumeThumbImage(thumb, for: state)
			}
		}
	}
#endif
