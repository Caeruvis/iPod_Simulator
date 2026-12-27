import SwiftUI

struct NanoInterface: View {
	@EnvironmentObject private var nano: NanoState
	@EnvironmentObject private var settings: AppPreferences
	@EnvironmentObject private var vm: MusicPlayerViewModel
	@StateObject private var battery = BatteryMonitor()
	@State private var volumeVisible = false
	@State private var volumeTask: Task<Void, Never>?

	// The existing apps lay out in this square; the shell scales it as one touch surface.
	static let canvas: CGFloat = 288
	private static let barHeight: CGFloat = 34
	private static let pageHeight = canvas - barHeight

	var body: some View {
		NanoShell(display: display) { key in
			switch key {
			case .minus:
				volume(-0.05)
			case .plus:
				volume(0.05)
			case .home:
				volumeVisible = false
				nano.home()
			}
		}
		.onDisappear { volumeTask?.cancel() }
		.onChange(of: nano.alarm) { _, fired in
			if fired {
				settings.click()
				settings.impact(.medium)
			}
		}
	}

	private func volume(_ delta: Float)
	{
		if vm.source == .local {
			vm.setVolume(vm.current_volume + delta)
		}
		volumeVisible = true
		volumeTask?.cancel()
		volumeTask = Task {
			try? await Task.sleep(for: .seconds(2))
			if !Task.isCancelled {
				volumeVisible = false
			}
		}
	}

	private var display: some View {
		ZStack {
			if nano.current == nil {
				NanoWallpaper()
			}
			VStack(spacing: 0) {
				statusBar
				ZStack {
					if let current = nano.current {
						content(current)
							.id(current)
							.frame(
								width: Self
									.canvas,
								height: Self
									.pageHeight
							)
							.background(
								Color(
									white:
										0.055
								)
							)
							.transition(.opacity)
					} else {
						NanoHome().transition(.opacity)
					}
				}
				.frame(
					width: Self.canvas,
					height: Self.pageHeight
				)
				.clipped()
				.animation(
					.easeOut(duration: 0.14),
					value: nano.path)
			}
			if volumeVisible {
				volumeIndicator
					.padding()
					.background(
						.ultraThinMaterial,
						in: RoundedRectangle(
							cornerRadius: 12)
					)
					.allowsHitTesting(vm.source != .local)
			}
			if nano.alarm {
				Button {
					nano.resetTimer()
				} label: {
					VStack(spacing: 12) {
						Image(systemName: "timer").font(
							.largeTitle
						).foregroundStyle(.orange)
						Text("计时结束").font(.headline)
						Text("关闭").foregroundStyle(
							.cyan)
					}
					.frame(
						maxWidth: .infinity,
						maxHeight: .infinity
					)
					.background(.black.opacity(0.90))
				}.accessibilityIdentifier("nano.alarm")
			}
		}
		.frame(width: Self.canvas, height: Self.canvas)
		.background(.black)
		.foregroundStyle(.white)
		.tint(.cyan)
		.dynamicTypeSize(.medium)
		.environment(\.colorScheme, .dark)
		.onChange(of: nano.current) { _, _ in volumeVisible = false }
	}

	@ViewBuilder private var volumeIndicator: some View {
		if vm.source == .local {
			let percent =
				"\(Int((vm.current_volume * 100).rounded()))%"
			Label(percent, systemImage: "speaker.wave.2.fill")
				.accessibilityElement(children: .ignore)
				.accessibilityLabel("音量")
				.accessibilityValue(percent)
				.accessibilityIdentifier("nano.volume")
		} else {
			SystemMusicVolume().frame(width: 198)
		}
	}

	private var statusBar: some View {
		ZStack {
			if let current = nano.current {
				Text(current.title).lineLimit(1)
					.font(
						.system(
							size: 16,
							weight: .semibold)
					)
					.frame(width: 170)
					.accessibilityIdentifier("nano.title")
			} else {
				TimelineView(.everyMinute) { tick in
					Text(
						tick.date,
						format: .dateTime.hour()
							.minute()
					)
					.font(
						.system(
							size: 16,
							weight: .semibold))
				}
			}
			HStack(spacing: 4) {
				if nano.current != nil {
					Button {
						nano.back()
					} label: {
						Image(
							systemName:
								"chevron.left"
						)
						.font(
							.system(
								size: 17,
								weight: .bold)
						)
						.frame(
							width: 46,
							height: Self.barHeight
						)
						.contentShape(Rectangle())
					}
					.accessibilityLabel("返回")
					.accessibilityIdentifier("nano.back")
				}
				Spacer()
				if vm.is_playing {
					Image(systemName: "play.fill").font(
						.system(size: 11))
				}
				BatteryIcon(
					monitor: battery,
					level: CGFloat(battery.battery_level),
					is_low_power_mode: battery
						.is_low_power_mode
				)
				.scaleEffect(0.78).frame(width: 24).padding(
					.trailing, 9)
			}
		}
		.frame(width: Self.canvas, height: Self.barHeight)
		.shadow(color: .black.opacity(0.45), radius: 1, y: 1)
		.background {
			if nano.current != nil {
				LinearGradient(
					colors: [
						Color(white: 0.23),
						Color(white: 0.055)
					],
					startPoint: .top, endPoint: .bottom)
			}
		}
	}

	@ViewBuilder private func content(_ page: NanoPage) -> some View
	{
		switch page {
		case .app(.music):
			NanoMusic()
		case .app(.playing):
			NanoPlaying()
		case .app(.settings):
			NanoSettings()
		case .app(.clock):
			NanoClock()
		case .app(.photos):
			NanoPhotos()
		case .viewer:
			NanoPhotoViewer()
		case .app(.radio):
			NanoRadio()
		case .app(.fitness):
			NanoFitness()
		case .history:
			NanoHistory()
		case .app(.genius):
			NanoGenius()
		case .app(.memos):
			NanoMemos()
		case .app(.podcasts):
			NanoGroups(category: .podcasts)
		case .groups(let category):
			NanoGroups(category: category)
		case .songs(let list):
			NanoTracks(group: list)
		}
	}
}
