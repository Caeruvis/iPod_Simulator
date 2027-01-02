import SwiftUI
import MediaPlayer

struct SystemMusicVolume: View {
	@EnvironmentObject private var vm: MusicPlayerViewModel

	var body: some View {
		HStack(spacing: 6) {
			Image(systemName: "speaker.fill").font(.caption)
			#if targetEnvironment(macCatalyst) || targetEnvironment(simulator)
				TimelineView(.periodic(from: .now, by: 0.2)) {
					_ in
					if let level = vm.systemVolume.level {
						Slider(
							value: Binding(
								get: {
									Double(
										level
									)
								},
								set: {
									_ = vm
										.systemVolume
										.setLevel(
											Float(
												$0
											)
										)
								}
							), in: 0 ... 1
						)
						.accessibilityLabel(
							"Apple Music 系统音量"
						)
						.accessibilityValue(
							"\(Int((level * 100).rounded()))%"
						)
						.accessibilityIdentifier(
							"music.output")
					} else {
						Image(
							systemName:
								"speaker.slash"
						)
						.accessibilityLabel(
							"此输出设备不支持调节音量")
					}
				}
			#else
				if let output = vm.systemVolume
					as? DeviceOutputVolume {
					SystemVolumeSlider(output: output)
						.frame(height: 26)
						.accessibilityLabel(
							"Apple Music 系统音量")
				}
			#endif
			Image(systemName: "speaker.wave.3.fill").font(.caption)
		}
	}
}

#if !targetEnvironment(macCatalyst) && !targetEnvironment(simulator)
	struct SystemVolumeSlider: UIViewRepresentable {
		let output: DeviceOutputVolume
		var style: ((MPVolumeView) -> Void)? = nil

		func makeUIView(context: Context) -> MPVolumeView
		{
			let view = MPVolumeView()
			style?(view)
			context.coordinator.ready = Task {
				@MainActor [weak view, weak output] in
				for _ in 0 ..< 12 {
					guard !Task.isCancelled, let view,
						let output
					else {
						return
					}
					if view.window != nil {
						if output.attach(view) {
							return
						}
					}
					try? await Task.sleep(
						for: .milliseconds(35))
				}
			}
			return view
		}
		func updateUIView(_ view: MPVolumeView, context: Context)
		{
			if view.window != nil {
				output.attach(view)
			}
		}

		final class Coordinator { var ready: Task<Void, Never>? }
		func makeCoordinator() -> Coordinator
		{
			Coordinator()
		}
		static func dismantleUIView(
			_ view: MPVolumeView, coordinator: Coordinator
		)
		{
			coordinator.ready?.cancel()
		}
	}
#endif
