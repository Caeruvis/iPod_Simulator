import SwiftUI

struct BatteryPalette {
	let base: Color
	let dark: Color
	let deep: Color

	init(level: CGFloat, low_power: Bool)
	{
		if level < 0 {
			base = .gray
			dark = Color(white: 0.5)
			deep = Color(white: 0.4)
		} else if low_power {
			base = .yellow
			dark = .dark_yellow
			deep = .deep_yellow
		} else if level < 0.2 {
			base = .red
			dark = .dark_red
			deep = .deep_red
		} else {
			base = .green
			dark = .dark_green
			deep = .deep_green
		}
	}

	var stops: [Gradient.Stop] {
		[
			.init(color: base, location: 0),
			.init(color: base.opacity(0.5), location: 0.25),
			.init(color: base.opacity(0.7), location: 0.5),
			.init(color: dark.opacity(0.8), location: 0.75),
			.init(color: deep, location: 1)
		]
	}
}

extension Color {
	static let dark_green = Color(red: 0.0, green: 0.3, blue: 0.0)
	static let deep_green = Color(red: 0.0, green: 0.15, blue: 0.0)
	static let dark_red = Color(red: 0.5, green: 0.0, blue: 0.0)
	static let deep_red = Color(red: 0.7, green: 0.0, blue: 0.0)
	static let dark_yellow = Color(red: 0.6, green: 0.5, blue: 0.0)
	static let deep_yellow = Color(red: 0.8, green: 0.7, blue: 0.0)
}
