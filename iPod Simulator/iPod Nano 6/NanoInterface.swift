import SwiftUI

extension EnvironmentValues {
	@Entry var nanoDrag: CGFloat = 0
	@Entry var nanoActive = true
}

struct NanoInterface: View {
	@EnvironmentObject private var nano: NanoState
	@EnvironmentObject private var settings: AppPreferences
	@EnvironmentObject private var vm: MusicPlayerViewModel
	@Environment(\.accessibilityReduceMotion) private var reduceMotion
	@StateObject private var battery = BatteryMonitor()
	@State private var volumeVisible = false
	@State private var volumeTask: Task<Void, Never>?
	@State private var drag = NanoSwipe()
	@GestureState private var dragging = false
	@State private var rotation = Angle.zero
	@GestureState private var turning = false

	// One coordinate space for the whole LCD. The shell scales it to the measured aperture.
	static let canvas: CGFloat = 288
	private var motion: Animation? {
		reduceMotion
			? nil
			: .timingCurve(0.22, 0.68, 0.32, 1, duration: 0.22)
	}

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
		.onDisappear {
			volumeTask?.cancel()
			drag = NanoSwipe()
		}
		.onChange(of: nano.alarm) { _, fired in
			if fired {
				settings.click()
				settings.impact(.medium)
			}
		}
	}

	private func volume(_ delta: Float)
	{
		vm.adjustVolume(by: delta)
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
			pages
				.contentShape(Rectangle())
				.simultaneousGesture(swipe)
				.simultaneousGesture(turn)
				.onChange(of: turning) { _, value in
					if !value {
						withAnimation(motion) {
							rotation = .zero
						}
					}
				}
				.onChange(of: dragging) { _, touching in
					// Cancellation (e.g. another recognizer or an interruption) has no onEnded.
					if !touching && drag.target != .idle {
						withAnimation(motion) {
							drag = NanoSwipe()
						}
					}
				}
				.onChange(of: nano.current) {
					drag = NanoSwipe()
					volumeVisible = false
				}
				.accessibilityAction(.escape) { nano.back() }
				.accessibilityElement(children: .contain)
				.accessibilityIdentifier("nano.display")
			if volumeVisible {
				volumeIndicator
					.padding(14)
					.background(
						.black.opacity(0.8),
						in: RoundedRectangle(
							cornerRadius: 10)
					)
					.overlay(
						RoundedRectangle(
							cornerRadius: 10
						).strokeBorder(
							.white.opacity(0.45))
					)
					.allowsHitTesting(vm.source != .local)
			}
			if nano.alarm {
				alarm
			}
		}
		.frame(width: Self.canvas, height: Self.canvas)
		.background(.black)
		.foregroundStyle(.white)
		.tint(.cyan)
		.font(.iPod(16))
		.dynamicTypeSize(.medium)
		.environment(\.colorScheme, .dark)
		.rotationEffect(
			.degrees(
				Double(nano.turns) * 90
					+ (reduceMotion ? 0 : rotation.degrees))
		)
	}

	private var pages: some View {
		ZStack {
			ZStack {
				NanoWallpaper()
				NanoHome()
				status(nil)
					.frame(
						maxHeight: .infinity,
						alignment: .top
					)
					.allowsHitTesting(false)
			}
			.environment(
				\.nanoDrag, nano.current == nil ? slide : 0
			)
			.allowsHitTesting(nano.current == nil)
			.accessibilityElement(
				children: nano.current == nil
					? .contain : .ignore
			)
			.accessibilityHidden(
				true, isEnabled: nano.current != nil)

			// Keep each previous screen and its scroll position stationary under the moving page.
			ForEach(Array(nano.path.enumerated()), id: \.offset) {
				index, page in
				layer(page, at: index)
					.zIndex(Double(index + 1))
					.transition(pageTransition(at: index))
			}
		}
		.frame(width: Self.canvas, height: Self.canvas)
		.clipped()
		.animation(motion, value: nano.path.count)
	}

	private func pageTransition(at index: Int) -> AnyTransition
	{
		guard !reduceMotion else {
			return .opacity
		}
		let current = index == nano.path.count - 1
		let remaining =
			current
			? drag.remainingSlide(width: Self.canvas) : Self.canvas
		return .asymmetric(
			insertion: .move(edge: .trailing),
			removal: .offset(x: remaining))
	}

	private var slide: CGFloat {
		!reduceMotion && drag.target == .pages ? drag.offset : 0
	}

	private func layer(_ page: NanoPage, at index: Int) -> some View
	{
		let active = index + 1 == nano.path.count
		let dark = page.fullScreen || page == .app(.fitness)
		let back = drag.target == .back && active && !reduceMotion
		return ScrollViewReader { proxy in
			VStack(spacing: 0) {
				if !page.fullScreen {
					status(page)
						.contentShape(Rectangle())
						.onTapGesture {
							withAnimation(motion) {
								proxy.scrollTo(
									"nano.top",
									anchor:
										.top
								)
							}
						}
						.nanoHomeHold()
				}
				content(page)
					.frame(
						maxWidth: .infinity,
						maxHeight: .infinity)
			}
		}
		.frame(width: Self.canvas, height: Self.canvas)
		.background {
			(dark ? Color.black : .white)
				.contentShape(Rectangle()).nanoHomeHold()
		}
		.foregroundStyle(dark ? Color.white : .black)
		.environment(\.colorScheme, dark ? .dark : .light)
		.environment(\.nanoDrag, active ? slide : 0)
		.environment(\.nanoActive, active)
		.tint(dark ? .white : .blue)
		.clipped()
		.allowsHitTesting(active && drag.target == .idle)
		.disabled(drag.target != .idle)
		.accessibilityElement(children: active ? .contain : .ignore)
		.accessibilityHidden(true, isEnabled: !active)
		.offset(x: back ? drag.offset : 0)
	}

	private var lyrics: Bool { vm.current_song?.lyrics.isEmpty == false }
	private var width: CGFloat {
		nano.current == nil ? nano.pageWidth : Self.canvas
	}

	// Exclude controls whose own horizontal drag has a different meaning.
	private func swipeAllowed(_ point: CGPoint) -> Bool
	{
		guard !nano.alarm, !nano.editing, rotation == .zero else {
			return false
		}
		switch nano.current {
		case .app(.playing):
			let scrubs =
				nano.controls == 1
				|| vm.current_song?.allowsResume == true
			return !nano.showControls || !scrubs
				|| !(209 ... 269).contains(point.y)
		case .app(.radio):
			return !(180 ... 246).contains(point.y)
		case .trackInfo:
			return point.y > 65
		case .viewer:
			return !nano.zoomed
		case .songs:
			return point.x < 258
		default:
			return true
		}
	}

	private var swipe: some Gesture {
		DragGesture(minimumDistance: 11)
			.updating($dragging) { _, state, _ in state = true }
			.onChanged { event in
				guard swipeAllowed(event.startLocation) else {
					return
				}
				let panel = nano.panel(
					photoCount: vm.pictures.count,
					lyrics: lyrics)
				drag = NanoSwipe.track(
					event.translation, index: panel.index,
					count: panel.count,
					width: width,
					canGoBack: nano.current != nil)
			}
			.onEnded { event in
				let step = drag.change(
					predicted: event.predictedEndTranslation
						.width, width: width)
				let panel = nano.panel(
					photoCount: vm.pictures.count,
					lyrics: lyrics)
				withAnimation(motion) {
					if step != 0
						&& swipeAllowed(
							event.startLocation) {
						if drag.target == .back {
							nano.back()
						} else {
							nano.selectPanel(
								panel.index
									+ step,
								photoCount: vm
									.pictures
									.count,
								lyrics: lyrics)
						}
					}
					drag = NanoSwipe()
				}
			}
	}

	private var turn: some Gesture {
		RotateGesture(minimumAngleDelta: .degrees(12))
			.updating($turning) { _, value, _ in value = true }
			.onChanged { rotation = $0.rotation }
			.onEnded { value in
				let steps = Int(
					(value.rotation.degrees / 90).rounded())
				withAnimation(motion) {
					nano.turns += steps
					rotation = .zero
				}
			}
	}

	@ViewBuilder private var volumeIndicator: some View {
		if vm.source == .local {
			let percent =
				"\(Int((vm.current_volume * 100).rounded()))%"
			HStack(spacing: 10) {
				Image(systemName: "speaker.fill")
				NanoMeter(
					fraction: Double(vm.current_volume),
					thumb: false
				).frame(width: 143)
				Image(systemName: "speaker.wave.3.fill")
			}
			.accessibilityElement(children: .ignore)
			.accessibilityLabel("音量").accessibilityValue(percent)
			.accessibilityIdentifier("nano.volume")
		} else {
			SystemMusicVolume().frame(width: 198)
		}
	}

	private var alarm: some View {
		Button {
			nano.resetTimer()
		} label: {
			VStack(spacing: 14) {
				Image(systemName: "timer").font(.largeTitle)
					.foregroundStyle(.orange)
				Text("计时结束").font(.iPod(21, weight: .bold))
				Text("关闭").foregroundStyle(.white).padding(
					.horizontal, 35
				).padding(.vertical, 9)
					.background(NanoGlass(tint: .blue))
			}
			.frame(maxWidth: .infinity, maxHeight: .infinity)
			.background(.black.opacity(0.95))
		}.accessibilityIdentifier("nano.alarm")
	}

	private func status(_ page: NanoPage?) -> some View
	{
		let light = page != nil && page != .app(.fitness)
		return ZStack {
			if let page {
				Text(page.title).lineLimit(1)
					.font(.iPod(20, weight: .bold))
					.padding(.leading, 12).padding(
						.trailing, 72
					)
					.frame(
						maxWidth: .infinity,
						alignment: .leading
					)
					.accessibilityIdentifier(
						"nano.title",
						isEnabled: page == nano.current)
			} else {
				TimelineView(.everyMinute) { tick in
					Text(
						tick.date,
						format: .dateTime.hour()
							.minute()
					)
					.font(.iPod(18, weight: .bold))
				}
			}
			HStack(spacing: 7) {
				Spacer()
				if vm.hasSelection {
					Image(
						systemName: vm.is_playing
							? "play.fill"
							: "pause.fill"
					)
					.font(.system(size: 15))
					.foregroundStyle(
						light ? Color.blue : .white)
				}
				NanoBattery(
					level: CGFloat(battery.battery_level),
					light: light)
			}
			.padding(.trailing, 8)
		}
		.frame(width: Self.canvas, height: 32)
		.foregroundStyle(light ? Color.black : .white)
		.shadow(
			color: light ? .white : .black.opacity(0.5),
			radius: light ? 0.3 : 1.2, y: 1
		)
		.background {
			if light {
				NanoSilverBar()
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
		case .app(.settings), .general, .homeSettings:
			NanoSettings(page: page)
		case .app(.clock):
			NanoClock()
		case .world:
			NanoWorld()
		case .laps:
			NanoLaps()
		case .app(.photos):
			NanoPhotos()
		case .viewer:
			NanoPhotoViewer()
		case .app(.radio):
			NanoRadio()
		case .stations:
			NanoStations()
		case .app(.fitness):
			NanoFitness()
		case .history:
			NanoHistory()
		case .app(.genius):
			NanoGenius()
		case .mixes:
			NanoMixList()
		case .app(.memos):
			NanoMemos()
		case .app(.podcasts):
			NanoGroups(category: .podcasts)
		case .groups(let category):
			NanoGroups(category: category)
		case .songs(let list):
			NanoTracks(group: list)
		case .trackInfo:
			NanoTrackInfo()
		}
	}
}

private struct NanoBattery: View {
	let level: CGFloat
	let light: Bool
	var body: some View {
		let stroke = light ? Color(white: 0.32) : .white
		HStack(spacing: 0) {
			Rectangle().strokeBorder(stroke, lineWidth: 1.5)
				.frame(width: 27, height: 14)
				.overlay(alignment: .leading) {
					if level >= 0 {
						let fill: Color =
							light
							? (level < 0.2
								? .red : .green)
							: .white
						Rectangle().fill(fill.gradient)
							.frame(
								width: min(
									1, level
								) * 22,
								height: 9
							).padding(.leading, 2.5)
					}
				}
			Rectangle().fill(stroke).frame(width: 2, height: 7)
		}
		.accessibilityLabel(
			level < 0 ? "电量未知" : "电量 \(Int(level * 100))%")
	}
}
