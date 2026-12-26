import SwiftUI

struct NanoInterface: View {
	@EnvironmentObject private var nano: NanoState
	@EnvironmentObject private var settings: AppPreferences
	@EnvironmentObject private var vm: MusicPlayerViewModel
	@StateObject private var battery = BatteryMonitor()
	@State private var volumeVisible = false
	@State private var volumeTask: Task<Void, Never>?

	var body: some View {
		VStack(spacing: 0) {
			HStack(spacing: 12) {
				sideKey("minus", label: "减小音量") {
					volume(-0.05)
				}
				sideKey("plus", label: "增大音量") { volume(0.05) }
				Spacer()
				sideKey("house.fill", label: "回到主屏幕", width: 62)
				{ nano.home() }
			}
			.padding(.horizontal, 24)
			ZStack {
				RoundedRectangle(
					cornerRadius: 26, style: .continuous
				)
				.fill(settings.finish.color)
				.overlay(metalHighlight)
				.shadow(
					color: .black.opacity(0.32), radius: 9,
					y: 6)
				RoundedRectangle(
					cornerRadius: 17, style: .continuous
				)
				.fill(
					LinearGradient(
						colors: [
							Color(white: 0.16),
							.black,
							Color(white: 0.045)
						],
						startPoint: .topLeading,
						endPoint: .bottomTrailing)
				)
				.frame(width: 315, height: 315)
				.overlay(
					RoundedRectangle(cornerRadius: 17)
						.strokeBorder(
							.white.opacity(0.28)))
				display
			}
			.frame(width: 340, height: 340)
		}
		.frame(width: 340, height: 360)
		.onDisappear { volumeTask?.cancel() }
		.onChange(of: nano.alarm) { _, fired in
			if fired {
				settings.click()
				settings.impact(.medium)
			}
		}
	}

	private var metalHighlight: some View {
		RoundedRectangle(cornerRadius: 26, style: .continuous)
			.fill(
				LinearGradient(
					stops: [
						.init(
							color: .white.opacity(
								0.52),
							location: 0),
						.init(
							color: .white.opacity(
								0.13),
							location: 0.20),
						.init(
							color: .clear,
							location: 0.48),
						.init(
							color: .black.opacity(
								0.11),
							location: 0.90),
						.init(
							color: .black.opacity(
								0.20),
							location: 1)
					], startPoint: .topLeading,
					endPoint: .bottomTrailing)
			)
			.overlay(
				RoundedRectangle(
					cornerRadius: 26, style: .continuous
				)
				.strokeBorder(
					.white.opacity(0.62), lineWidth: 1.4))
	}

	private func sideKey(
		_ icon: String, label: String, width: CGFloat = 40,
		action: @escaping () -> Void
	) -> some View
	{
		Button(action: action) {
			Image(systemName: icon).font(
				.system(size: 11, weight: .bold)
			)
			.foregroundStyle(Color(white: 0.24))
			.frame(width: width, height: 20)
			.background(
				LinearGradient(
					colors: [.gray, .white, .gray],
					startPoint: .leading,
					endPoint: .trailing),
				in: RoundedRectangle(cornerRadius: 5)
			)
			.padding(.vertical, 9).contentShape(Rectangle())
		}.buttonStyle(.plain).accessibilityLabel(label).frame(
			height: 17)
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
			VStack(spacing: 0) {
				statusBar
				ZStack {
					if let current = nano.current {
						content(current)
							.id(current)
							.frame(
								width: 288,
								height: 254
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
				.frame(width: 288, height: 254)
				.clipped()
				.animation(
					.easeOut(duration: 0.14),
					value: nano.path)
			}
			if volumeVisible {
				Group {
					if vm.source == .local {
						Label(
							"\(Int((vm.current_volume * 100).rounded()))%",
							systemImage:
								"speaker.wave.2.fill"
						)
					} else {
						SystemMusicVolume().frame(
							width: 198)
					}
				}
				.padding().background(
					.ultraThinMaterial,
					in: RoundedRectangle(cornerRadius: 12))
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
		.frame(width: 288, height: 288)
		.background(.black)
		.foregroundStyle(.white)
		.tint(.cyan)
		.clipShape(RoundedRectangle(cornerRadius: 4))
		.dynamicTypeSize(.medium)
		.environment(\.colorScheme, .dark)
		.onChange(of: nano.current) { _, _ in volumeVisible = false }
	}

	private var statusBar: some View {
		ZStack {
			if let current = nano.current {
				Text(current.title).lineLimit(1).font(
					.system(size: 15, weight: .semibold)
				)
				.frame(width: 173)
				.accessibilityIdentifier("nano.title")
			} else {
				TimelineView(.periodic(from: .now, by: 1)) {
					tick in
					Text(
						tick.date,
						format: .dateTime.hour()
							.minute()
					).font(
						.system(
							size: 14,
							weight: .semibold))
				}
			}
			HStack {
				if nano.current != nil {
					Button {
						nano.back()
					} label: {
						Image(
							systemName:
								"chevron.left"
						).font(
							.system(
								size: 17,
								weight: .bold)
						)
						.frame(width: 42, height: 34)
						.contentShape(Rectangle())
					}.accessibilityLabel("返回")
						.accessibilityIdentifier(
							"nano.back")
				} else {
					Text("iPod").font(
						.system(size: 13, weight: .bold)
					).padding(.leading, 9)
				}
				Spacer()
				if vm.is_playing {
					Image(systemName: "play.fill").font(
						.system(size: 10))
				}
				BatteryIcon(
					monitor: battery,
					level: CGFloat(battery.battery_level),
					is_low_power_mode: battery
						.is_low_power_mode
				)
				.scaleEffect(0.7).frame(width: 23).padding(
					.trailing, 9)
			}
		}
		.frame(width: 288, height: 34)
		.background(
			LinearGradient(
				colors: [
					Color(white: 0.23), Color(white: 0.055)
				],
				startPoint: .top, endPoint: .bottom))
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

private struct NanoHome: View {
	@EnvironmentObject private var nano: NanoState
	@EnvironmentObject private var settings: AppPreferences

	var body: some View {
		VStack(spacing: 0) {
			TabView(selection: $nano.page) {
				ForEach(NanoState.pages.indices, id: \.self) {
					page in
					LazyVGrid(
						columns: [
							GridItem(.fixed(124)),
							GridItem(.fixed(124))
						], spacing: 8
					) {
						ForEach(NanoState.pages[page]) {
							app in
							Button {
								settings.impact()
								nano.open(
									.app(
										app
									))
							} label: {
								VStack(
									spacing:
										4
								) {
									NanoIcon(
										app:
											app
									)
									Text(
										app
											.rawValue
									).font(
										.system(
											size:
												13,
											weight:
												.medium
										)
									)
									.lineLimit(
										1
									)
									.shadow(
										color:
											.black,
										radius:
											2,
										y:
											1
									)
								}
								.frame(
									width:
										118,
									height:
										105
								).contentShape(
									Rectangle()
								)
							}
							.buttonStyle(.plain)
							.accessibilityIdentifier(
								"nano.app.\(String(describing: app))"
							)
						}
					}
					.frame(
						maxHeight: .infinity,
						alignment: .top
					).padding(.top, 7)
					.tag(page)
				}
			}
			.tabViewStyle(.page(indexDisplayMode: .never))
			.accessibilityIdentifier("nano.pages")
			HStack(spacing: 7) {
				ForEach(NanoState.pages.indices, id: \.self) {
					page in
					Circle().fill(
						.white.opacity(
							page == nano.page
								? 1 : 0.36)
					).frame(width: 6, height: 6)
				}
			}
			.frame(height: 19)
			.accessibilityElement(children: .ignore)
			.accessibilityLabel(
				"第 \(nano.page + 1) 页，共 \(NanoState.pages.count) 页"
			)
			.accessibilityIdentifier("nano.page")
		}
		.background(
			RadialGradient(
				colors: [
					Color(
						red: 0.11, green: 0.17,
						blue: 0.25), .black
				],
				center: .topLeading, startRadius: 0,
				endRadius: 340))
	}
}

private struct NanoIcon: View {
	let app: NanoApp

	var body: some View {
		ZStack {
			RoundedRectangle(cornerRadius: 18, style: .continuous)
				.fill(
					LinearGradient(
						colors: colors,
						startPoint: .top,
						endPoint: .bottom))
			if app == .clock {
				TimelineView(.periodic(from: .now, by: 1)) {
					tick in
					AnalogFace(date: tick.date).padding(5)
				}
			} else {
				Image(systemName: app.icon)
					.font(
						.system(
							size: app == .playing
								? 37 : 42,
							weight: .medium)
					)
					.foregroundStyle(.white)
					.shadow(
						color: .black.opacity(0.27),
						radius: 1.5, y: 2)
			}
			ellipse
		}
		.frame(width: 78, height: 78)
		.clipShape(
			RoundedRectangle(cornerRadius: 18, style: .continuous)
		)
		.overlay(
			RoundedRectangle(cornerRadius: 18, style: .continuous)
				.strokeBorder(
					.white.opacity(0.26), lineWidth: 0.8)
		)
		.shadow(color: .black.opacity(0.38), radius: 3, y: 2)
		.accessibilityHidden(true)
	}

	private var ellipse: some View {
		Ellipse().fill(
			LinearGradient(
				colors: [
					.white.opacity(0.57),
					.white.opacity(0.06)
				],
				startPoint: .top, endPoint: .bottom)
		).frame(width: 126, height: 68).offset(y: -33)
	}

	private var colors: [Color] {
		switch app {
		case .music:
			[
				.yellow, .orange,
				Color(red: 0.99, green: 0.29, blue: 0.01)
			]
		case .playing:
			[.cyan, .blue, .indigo]
		case .clock:
			[Color(white: 0.25), .black]
		case .photos:
			[.mint, .teal, .blue]
		case .settings:
			[Color(white: 0.76), Color(white: 0.24)]
		case .radio:
			[.orange, .red]
		case .fitness:
			[.green, Color(red: 0, green: 0.48, blue: 0.22)]
		case .genius:
			[.cyan, .indigo]
		case .podcasts:
			[.purple, .indigo]
		case .memos:
			[Color(white: 0.55), Color(white: 0.12)]
		}
	}
}
