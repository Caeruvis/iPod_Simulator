import SwiftUI

struct Screen: View {
	@EnvironmentObject private var menu: MenuCase

	var body: some View {
		ZStack {
			RoundedRectangle(
				cornerSize: CGSize(width: 10, height: 10)
			)
			.foregroundStyle(.black)
			.frame(width: 294.4, height: 220.8)

			MainMenuView()
				.frame(width: 288, height: 216)
				.background(.white)
				.overlay {
					Color.black.opacity(
						1 - Double(menu.backlight) / 100
					)
					.allowsHitTesting(false)
				}
				.clipShape(RoundedRectangle(cornerRadius: 8))
		}
		.environment(\.colorScheme, .light)
		.font(.iPod(17))
		.dynamicTypeSize(.large)
	}
}
