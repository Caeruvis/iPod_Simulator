import SwiftUI

struct iPodClassic: View {
	@EnvironmentObject private var vm: MusicPlayerViewModel
	@EnvironmentObject private var menu: MenuCase
	@EnvironmentObject private var settings: AppPreferences

	var body: some View {
		let metal = settings.finish.color
		ZStack(alignment: .top) {
			RoundedRectangle(cornerRadius: 30, style: .continuous)
				.fill(
					LinearGradient(
						colors: [
							metal,
							metal.opacity(0.85),
							metal
						],
						startPoint: .leading,
						endPoint: .trailing)
				)
				.overlay {
					RoundedRectangle(
						cornerRadius: 30,
						style: .continuous
					)
					.fill(
						LinearGradient(
							colors: [
								.white.opacity(
									0.36),
								.clear,
								.black.opacity(
									0.08)
							],
							startPoint: .top,
							endPoint: .bottom))
				}
				.overlay {
					RoundedRectangle(
						cornerRadius: 30,
						style: .continuous
					)
					.strokeBorder(
						.white.opacity(0.55),
						lineWidth: 1.5)
				}
				.shadow(
					color: .black.opacity(0.24), radius: 12,
					y: 7)
			VStack(spacing: 20) {
				Screen()
					.frame(height: 275)
				ClickWheel { input in
					menu.handle(input, player: vm)
				}
			}
		}
		.frame(width: 340, height: 569)
		.onDisappear {
			menu.hideLetter()
			menu.stopVideo()
		}
	}
}
