import SwiftUI

@main
struct iPodSimulatorApp: App {
	@StateObject private var player = MusicPlayerViewModel()
	@StateObject private var preferences = AppPreferences()

	init()
	{
		PodFont.configureControls()
	}

	var body: some Scene {
		WindowGroup {
			ContentView()
				.environmentObject(player)
				.environmentObject(preferences)
				.statusBar(hidden: true)
		}
	}
}
