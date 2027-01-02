import SwiftUI

struct NanoSettings: View {
	@EnvironmentObject private var nano: NanoState
	@EnvironmentObject private var vm: MusicPlayerViewModel
	@EnvironmentObject private var settings: AppPreferences
	let page: NanoPage

	var body: some View {
		ScrollView {
			VStack(spacing: 0) {
				Color.clear.frame(height: 0).id("nano.top")
				switch page {
				case .general:
					NanoRow(title: "主屏幕") {
						nano.open(.homeSettings)
					}
					.accessibilityIdentifier(
						"nano.settings.home")
					NanoRow(title: "世界时钟") {
						nano.open(.world)
					}
					.accessibilityIdentifier(
						"nano.settings.world")
					option("提示音", settings.sounds, "sounds")
					{ settings.sounds.toggle() }
					option(
						"触感", settings.haptics,
						"haptics"
					) { settings.haptics.toggle() }
				case .homeSettings:
					option(
						"小图标", nano.smallIcons,
						"smallIcons",
						nano.toggleIconSize)
				default:
					NanoRow(title: "通用") {
						nano.open(.general)
					}
					.accessibilityIdentifier(
						"nano.settings.general")
					option(
						"随机播放", vm.shuffleEnabled,
						"shuffle"
					) { vm.shuffleEnabled.toggle() }
					NanoRow(
						title: "重复",
						value: vm.repeatMode.rawValue
					) { vm.repeatMode = vm.repeatMode.next }
					NanoRow(
						title: "机身颜色",
						value: settings.finish.rawValue
					) {
						let finishes = ShellFinish
							.allCases
						let current =
							finishes.firstIndex(
								of: settings
									.finish)
							?? 0
						settings.finish =
							finishes[
								(current + 1)
									% finishes
									.count]
					}
					.accessibilityIdentifier(
						"nano.settings.finish"
					)
					.accessibilityValue(
						settings.finish.rawValue)
					Text(
						"iPod Nano · \(vm.source.rawValue)"
					).font(.iPod(12)).foregroundStyle(
						.secondary
					).padding(12)
				}
			}
		}
	}

	private func option(
		_ title: String, _ value: Bool, _ key: String,
		_ action: @escaping () -> Void
	) -> some View
	{
		NanoRow(title: title, toggle: value, action: action)
			.accessibilityIdentifier("nano.settings." + key)
			.accessibilityValue(value ? "开启" : "关闭")
	}
}
