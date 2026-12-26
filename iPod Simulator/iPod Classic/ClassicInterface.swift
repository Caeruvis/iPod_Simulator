import SwiftUI

extension ShellFinish {
	/// Classic and Shuffle use the original Silver asset, independent of nano.
	var caseColor: Color { self == .silver ? Color(.silver) : color }
}

struct iPodClassic: View {
	@EnvironmentObject private var vm: MusicPlayerViewModel
	@EnvironmentObject private var menu: MenuCase
	@EnvironmentObject private var settings: AppPreferences

	static let size = CGSize(width: 339.9, height: 569.25)

	var body: some View {
		ZStack(alignment: .top) {
			RoundedRectangle(
				cornerSize: CGSize(width: 30, height: 30)
			)
			.frame(width: Self.size.width, height: Self.size.height)
			.foregroundStyle(settings.finish.caseColor)
			.overlay(
				RoundedRectangle(cornerRadius: 30)
					.fill(
						LinearGradient(
							colors: [
								.white.opacity(
									0.4),
								.clear
							],
							startPoint: .top,
							endPoint: .center)
					)
					.blendMode(.screen)
			)
			.shadow(color: .grey, radius: 10)

			VStack(spacing: 20) {
				Screen().frame(height: 275)
				ClickWheel { input in
					menu.handle(
						input, player: vm,
						preferences: settings)
				}
			}
		}
		.sheet(isPresented: $menu.showsLibrary) {
			LibraryManager().environmentObject(vm)
		}
		.onDisappear {
			menu.hideLetter()
			menu.stopVideo()
		}
	}
}
