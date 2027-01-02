import SwiftUI
import AudioToolbox

enum DeviceStyle: String, CaseIterable, Identifiable {
	case classic = "iPod Classic"
	case shuffle = "iPod Shuffle 4"
	case nano = "iPod Nano"
	var id: String { rawValue }
	var symbol: String {
		switch self {
		case .classic:
			"ipod"
		case .shuffle:
			"shuffle"
		case .nano:
			"square.grid.2x2.fill"
		}
	}
}

enum ShellFinish: String, CaseIterable {
	case silver = "银色"
	case graphite = "石墨"
	case ocean = "海蓝"
	case rose = "玫红"

	var color: Color {
		switch self {
		case .silver:
			Color(white: 0.78)
		case .graphite:
			Color(white: 0.26)
		case .ocean:
			Color(red: 0.13, green: 0.55, blue: 0.78)
		case .rose:
			Color(red: 0.84, green: 0.22, blue: 0.4)
		}
	}
}

enum Appearance: String, CaseIterable {
	case system = "跟随系统"
	case light = "浅色"
	case dark = "深色"

	var scheme: ColorScheme? {
		switch self {
		case .system:
			nil
		case .light:
			.light
		case .dark:
			.dark
		}
	}
}

@MainActor
final class AppPreferences: ObservableObject {
	private let storage: UserDefaults?
	@Published var device: DeviceStyle {
		didSet {
			storage?.set(device.rawValue, forKey: "app.device")
		}
	}
	@Published var finish: ShellFinish {
		didSet {
			storage?.set(finish.rawValue, forKey: "app.finish")
		}
	}
	@Published var appearance: Appearance {
		didSet {
			storage?.set(
				appearance.rawValue, forKey: "app.appearance")
		}
	}
	@Published var haptics: Bool {
		didSet {
			storage?.set(haptics, forKey: "app.haptics")
		}
	}
	@Published var sounds: Bool {
		didSet {
			storage?.set(sounds, forKey: "app.sounds")
		}
	}
	@Published var voiceOver: Bool {
		didSet {
			storage?.set(voiceOver, forKey: "app.voiceOver")
		}
	}

	init(defaults: UserDefaults? = .standard)
	{
		storage = defaults
		let savedDevice = defaults?.string(forKey: "app.device") ?? ""
		device =
			savedDevice == "iPod nano 6"
			? .nano
			: (DeviceStyle(rawValue: savedDevice) ?? .classic)
		finish =
			ShellFinish(
				rawValue: defaults?.string(forKey: "app.finish")
					?? "") ?? .silver
		appearance =
			Appearance(
				rawValue: defaults?.string(
					forKey: "app.appearance") ?? "")
			?? .system
		haptics =
			defaults?.object(forKey: "app.haptics") == nil
			|| defaults?.bool(forKey: "app.haptics") == true
		sounds =
			defaults?.object(forKey: "app.sounds") == nil
			|| defaults?.bool(forKey: "app.sounds") == true
		voiceOver =
			defaults?.object(forKey: "app.voiceOver") == nil
			|| defaults?.bool(forKey: "app.voiceOver") == true
	}

	func impact(_ style: UIImpactFeedbackGenerator.FeedbackStyle = .light)
	{
		guard haptics else {
			return
		}
		#if !targetEnvironment(macCatalyst)
			UIImpactFeedbackGenerator(style: style).impactOccurred()
		#endif
	}

	func click()
	{
		if sounds {
			AudioServicesPlaySystemSound(1104)
		}
	}
}
