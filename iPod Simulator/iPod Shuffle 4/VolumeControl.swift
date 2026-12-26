import SwiftUI
import MediaPlayer

/// MusicKit uses the device output. Expose Apple's volume control rather than
/// traversing a hidden MPVolumeView or reporting a fictional per-song gain.
struct SystemMusicVolume: View {
	var body: some View {
		HStack(spacing: 8) {
			Image(systemName: "speaker.wave.2.fill").font(.caption)
			#if targetEnvironment(macCatalyst) || targetEnvironment(simulator)
				Text("请使用系统音量键").font(.caption)
			#else
				SystemVolumeSlider().frame(height: 23)
			#endif
		}
		.accessibilityLabel("Apple Music 系统音量")
	}
}

#if !targetEnvironment(macCatalyst) && !targetEnvironment(simulator)
	private struct SystemVolumeSlider: UIViewRepresentable {
		func makeUIView(context: Context) -> MPVolumeView
		{
			let volume = MPVolumeView()
			volume.setVolumeThumbImage(
				UIImage(systemName: "circle.fill"),
				for: .highlighted)
			return volume
		}

		func updateUIView(_ ui_view: MPVolumeView, context: Context)
		{}
	}
#endif
