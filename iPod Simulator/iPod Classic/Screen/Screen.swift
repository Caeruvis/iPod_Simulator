import SwiftUI

struct Screen: View {
	@EnvironmentObject private var menu: MenuCase
	var body: some View {
		MainMenuView()
			.frame(width: 288, height: 216)
			.background(Color.white)
			.overlay(
				Color.black.opacity(
					1 - Double(menu.backlight) / 100
				).allowsHitTesting(false)
			)
			.clipShape(RoundedRectangle(cornerRadius: 6))
			.padding(3.2)
			.background(
				.black, in: RoundedRectangle(cornerRadius: 10)
			)
			.shadow(color: .white.opacity(0.72), radius: 0.7, y: 1)
			.environment(\.colorScheme, .light)
			.dynamicTypeSize(.medium)
	}
}
