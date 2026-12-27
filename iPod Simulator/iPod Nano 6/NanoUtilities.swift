import SwiftUI

struct NanoRadio: View {
	@EnvironmentObject private var radio: RadioTuner
	@EnvironmentObject private var vm: MusicPlayerViewModel
	@EnvironmentObject private var nano: NanoState
	@State private var origin: Int?
	@State private var compact = false
	@Environment(\.accessibilityReduceMotion) private var reduceMotion

	static func frequency(_ value: Int) -> String
	{
		String(format: "%.1f", Double(value) / 10)
	}

	var body: some View {
		let saved = radio.favorites.contains(radio.frequency)
		ZStack {
			RadialGradient(
				colors: [
					Color(
						red: 0.07, green: 0.17,
						blue: 0.3), .black
				], center: .center,
				startRadius: 0, endRadius: 175
			).nanoHomeHold()
			if compact {
				readout
					.transition(.opacity)
			} else {
				NanoPanels(count: 2, selection: nano.radioPanel)
				{ index in
					if index == 0 {
						tuner
					} else {
						NanoRadioReplay()
					}
				}
				readout.frame(
					maxHeight: .infinity, alignment: .top)
				NanoDots(count: 2, selected: nano.radioPanel)
					.position(x: 144, y: 271)
					.allowsHitTesting(false)
			}
			HStack {
				Button(action: radio.favorite) {
					Image(
						systemName: saved
							? "star.fill" : "star"
					)
					.foregroundStyle(saved ? .cyan : .white)
					.frame(width: 48, height: 50)
					.contentShape(Rectangle())
				}
				.accessibilityIdentifier("nano.radio.save")
				.accessibilityLabel("收藏电台")
				.accessibilityValue(saved ? "已收藏" : "未收藏")
				Spacer()
				Button {
					nano.open(.stations)
				} label: {
					Image(systemName: "info.circle.fill")
						.frame(width: 48, height: 50)
						.contentShape(Rectangle())
				}
				.accessibilityLabel("个人收藏")
				.accessibilityIdentifier("nano.radio.info")
			}.font(.system(size: 24)).position(x: 144, y: 267)
		}
		.animation(
			reduceMotion ? nil : .easeInOut(duration: 0.17),
			value: compact
		)
		.onChange(of: nano.radioPanel) { compact = false }
		.buttonStyle(NanoPanelButton())
		.onDisappear { radio.stop() }
		.onChange(of: vm.is_playing) { _, playing in
			if playing {
				radio.stop()
			}
		}
		.onChange(of: vm.current_volume) { _, volume in
			radio.updateVolume(volume)
		}
	}

	private var readout: some View {
		VStack(spacing: 0) {
			HStack(alignment: .firstTextBaseline, spacing: 4) {
				Text(Self.frequency(radio.frequency))
					.font(
						.system(
							size: compact ? 95 : 44,
							weight: .bold)
					)
					.monospacedDigit().minimumScaleFactor(
						0.7
					)
					.accessibilityIdentifier(
						"nano.frequency")
				Text("FM").font(
					.system(
						size: compact ? 26 : 18,
						weight: .bold))
			}
			.foregroundStyle(.white.opacity(0.87)).lineLimit(1)
			.frame(height: compact ? 106 : 61)
			Text(radio.error ?? "模拟 FM · 仅播放调频底噪")
				.font(.system(size: 17)).foregroundStyle(
					.secondary
				).lineLimit(1)
		}
		.padding(.horizontal, 7)
		.contentShape(Rectangle())
		.onTapGesture { compact.toggle() }
		.nanoHomeHold()
	}

	private var tuner: some View {
		HStack(spacing: 0) {
			tune(-1)
			Button {
				radio.toggle(player: vm)
			} label: {
				NanoMetalIcon(
					name: radio.timeline != nil
						? "stop.fill" : "play.fill",
					size: 40
				)
				.frame(width: 96, height: 88).contentShape(
					Rectangle())
			}
			.accessibilityIdentifier("nano.radio.play")
			.accessibilityLabel(radio.timeline == nil ? "播放" : "停止")
			.accessibilityValue(
				radio.playing
					? "播放中"
					: radio.timeline == nil ? "已停止" : "已暂停")
			tune(1)
		}
		.position(x: 144, y: 133)
		.overlay { scale.position(x: 144, y: 216) }
	}

	private func tune(_ step: Int) -> some View
	{
		Button {
			radio.tune(radio.frequency + step)
		} label: {
			NanoMetalIcon(
				name: step > 0
					? "forward.end.fill"
					: "backward.end.fill", size: 39
			)
			.frame(width: 96, height: 88).contentShape(Rectangle())
		}
		.accessibilityLabel(step > 0 ? "提高频率" : "降低频率")
		.accessibilityIdentifier(
			step > 0 ? "nano.radio.up" : "nano.radio.down")
	}

	private var scale: some View {
		Canvas { ctx, size in
			let middle = size.width / 2
			for i in -13 ... 13 {
				let value = radio.frequency + i
				guard RadioTuner.band.contains(value) else {
					continue
				}
				let x = middle + CGFloat(i) * 12
				let major = value.isMultiple(of: 10)
				if major {
					let label = Text(String(value / 10))
						.font(
							.system(
								size: 20,
								weight: .bold)
						).foregroundColor(.white)
					ctx.draw(
						label, at: CGPoint(x: x, y: 16))
				}
				let tick = CGRect(
					x: x, y: major ? 33 : 39, width: 1,
					height: major ? 13 : 7)
				ctx.fill(Path(tick), with: .color(.gray))
			}
			ctx.fill(
				Path(
					CGRect(
						x: middle - 1.5, y: 0, width: 3,
						height: 42)), with: .color(.red)
			)
			var needle = Path()
			needle.move(to: CGPoint(x: middle, y: 34))
			needle.addLine(to: CGPoint(x: middle - 7, y: 45))
			needle.addLine(to: CGPoint(x: middle + 7, y: 45))
			ctx.fill(needle, with: .color(.orange))
		}
		.frame(height: 54)
		.background(
			LinearGradient(
				colors: [.black, Color(white: 0.14), .black],
				startPoint: .top, endPoint: .bottom)
		)
		.contentShape(Rectangle())
		.gesture(
			DragGesture(minimumDistance: 1)
				.onChanged { event in
					let start = origin ?? radio.frequency
					origin = start
					radio.tune(
						start
							- Int(
								(event
									.translation
									.width
									/ 12)
									.rounded()
							))
				}
				.onEnded { _ in origin = nil }
		)
		.accessibilityElement(children: .ignore).accessibilityLabel(
			"调频"
		)
		.accessibilityValue(Self.frequency(radio.frequency))
		.accessibilityAdjustableAction {
			radio.tune(
				radio.frequency + ($0 == .increment ? 1 : -1))
		}
	}
}

private struct NanoRadioReplay: View {
	@EnvironmentObject private var radio: RadioTuner
	@EnvironmentObject private var vm: MusicPlayerViewModel
	@EnvironmentObject private var nano: NanoState
	@Environment(\.nanoActive) private var active

	var body: some View {
		HStack(spacing: 0) {
			jump(-30)
			Button {
				radio.togglePause(player: vm)
			} label: {
				NanoMetalIcon(
					name: radio.playing
						? "pause.fill" : "play.fill",
					size: 44
				)
				.frame(width: 96, height: 88).contentShape(
					Rectangle())
			}
			.accessibilityIdentifier("nano.radio.pause")
			.accessibilityLabel(radio.playing ? "实时暂停" : "播放")
			.accessibilityValue(
				radio.playing
					? "播放中"
					: radio.timeline == nil ? "已停止" : "已暂停")
			jump(30)
		}
		.position(x: 144, y: 133)
		.overlay {
			let refresh =
				active && nano.radioPanel == 1
				&& radio.timeline != nil
			TimelineView(
				.animation(
					minimumInterval: 0.2, paused: !refresh)
			) { tick in
				slider(at: tick.date)
			}.position(x: 144, y: 223)
		}
	}

	private func jump(_ seconds: TimeInterval) -> some View
	{
		Button {
			if let clock = radio.timeline {
				let now = Date()
				radio.seek(
					clock.position(at: now) + seconds,
					at: now)
			}
		} label: {
			NanoMetalIcon(
				name: seconds > 0
					? "forward.fill" : "gobackward.30",
				size: 40
			)
			.frame(width: 96, height: 88).contentShape(Rectangle())
		}
		.accessibilityLabel(seconds > 0 ? "快进 30 秒" : "后退 30 秒")
		.accessibilityIdentifier(
			seconds > 0 ? "nano.radio.later" : "nano.radio.earlier"
		)
		.disabled(radio.timeline == nil)
		.opacity(radio.timeline == nil ? 0.4 : 1)
	}

	private func slider(at date: Date) -> some View
	{
		let window = radio.timeline?.window(at: date) ?? 0 ... 0
		let position = radio.timeline?.position(at: date) ?? 0
		let span = max(0.01, window.upperBound - window.lowerBound)
		let fraction = min(
			1, max(0, (position - window.lowerBound) / span))
		let delay = Int((window.upperBound - position).rounded())
		return ZStack(alignment: .leading) {
			Color(white: 0.22)
			Rectangle().fill(Color(white: 0.9).gradient).frame(
				width: fraction * 264)
			Image(systemName: "triangle.fill").font(
				.system(size: 10)
			)
			.foregroundStyle(.orange).offset(
				x: fraction * 264 - 5, y: 10)
		}
		.frame(width: 264, height: 12)
		.frame(height: 44).contentShape(Rectangle())
		.gesture(
			DragGesture(minimumDistance: 0).onChanged {
				radio.seek(
					window.lowerBound + span * $0.location.x
						/ 264, at: date)
			}
		)
		.accessibilityElement(children: .ignore)
		.accessibilityLabel("模拟 FM 回放").accessibilityValue(
			"落后 \(delay) 秒"
		)
		.accessibilityIdentifier("nano.radio.progress")
	}
}

struct NanoStations: View {
	@EnvironmentObject private var radio: RadioTuner
	@EnvironmentObject private var nano: NanoState
	var body: some View {
		if radio.favorites.isEmpty {
			Text("暂无收藏频率").foregroundStyle(.secondary)
		} else {
			ScrollView {
				LazyVStack(spacing: 0) {
					Color.clear.frame(height: 0).id(
						"nano.top")
					ForEach(radio.favorites, id: \.self) {
						value in
						NanoRow(
							title:
								NanoRadio
								.frequency(
									value)
								+ " FM",
							icon: "star.fill"
						) {
							radio.tune(value)
							nano.back()
						}
					}
				}
			}
		}
	}
}

struct NanoFitness: View {
	@EnvironmentObject private var log: FitnessLog
	@EnvironmentObject private var nano: NanoState
	@Environment(\.scenePhase) private var phase

	var body: some View {
		VStack(spacing: 6) {
			switch log.access {
			case .ready:
				walk
			case .waiting:
				ProgressView("正在读取步数…")
			case .idle:
				message("查看今日步数和运动记录", action: "允许读取运动数据")
			case .denied:
				message("运动数据不可用，请在系统设置中允许访问。")
			case .unavailable:
				message("此设备不支持计步，运动数据不可用。")
			case .failed:
				message("暂时无法读取步数", action: "重试")
			}
			Button {
				nano.open(.history)
			} label: {
				HStack {
					Image(
						systemName:
							"clock.arrow.circlepath"
					).foregroundStyle(.red)
					Text("历史记录").bold()
					Spacer()
					Image(systemName: "chevron.right")
						.foregroundStyle(.red)
				}.foregroundStyle(.black).padding(
					.horizontal, 12
				)
				.frame(height: 46).background(
					.white.gradient,
					in: RoundedRectangle(cornerRadius: 10))
			}
			.accessibilityIdentifier("nano.fitness.history")
			.font(.system(size: 20))
		}
		.padding(.horizontal, 8)
		.frame(maxWidth: .infinity, maxHeight: .infinity)
		.background(
			LinearGradient(
				colors: [
					.black,
					Color(
						red: 0.33, green: 0.025,
						blue: 0.01),
					Color(
						red: 0.62, green: 0.07,
						blue: 0.02)
				], startPoint: .top, endPoint: .bottom)
		)
		.onAppear { log.refresh() }
		.onDisappear { log.stopUpdates() }
		.onReceive(
			NotificationCenter.default.publisher(
				for: .NSCalendarDayChanged)
		) { _ in log.refresh() }
		.onChange(of: phase) { _, phase in
			if phase == .active && log.access != .waiting {
				log.refresh()
			}
		}
	}

	private func message(_ text: String, action: String? = nil) -> some View
	{
		VStack(spacing: 12) {
			Image(systemName: "figure.walk").font(.largeTitle)
				.foregroundStyle(.white)
			Text(text).font(.subheadline).multilineTextAlignment(
				.center)
			if let action {
				Button(action) { log.refresh(request: true) }
					.buttonStyle(
						NanoGlassButton(tint: .orange)
					).frame(width: 208)
			}
		}.frame(height: 166)
	}

	private var walk: some View {
		VStack(spacing: 6) {
			Text("今日 \(log.steps) 步").font(.title2.bold())
				.foregroundStyle(.green)
			TimelineView(.periodic(from: .now, by: 1)) { tick in
				let current = log.current(at: tick.date)
				Text(
					"\(playbackTime(current?.duration ?? 0))  ·  约 \(Int((current?.kilocalories ?? 0).rounded())) 千卡"
				)
				.monospacedDigit()
			}
			Stepper(
				"体重  \(log.weight) kg", value: $log.weight,
				in: 20 ... 250
			)
			.font(.caption).disabled(log.started != nil)
			Text("按中速步行和计时长度估算").font(.caption2).foregroundStyle(
				.secondary)
			Button(log.started == nil ? "开始步行" : "结束并保存") {
				log.toggle(at: .now)
			}
			.buttonStyle(NanoGlassButton(tint: .orange)).frame(
				width: 180)
		}
	}
}

struct NanoHistory: View {
	@EnvironmentObject private var log: FitnessLog

	var body: some View {
		if log.records.isEmpty {
			Text("暂无运动记录").foregroundStyle(.secondary)
		} else {
			ScrollView {
				LazyVStack(spacing: 10) {
					ForEach(log.records) { record in
						VStack(
							alignment: .leading,
							spacing: 3
						) {
							Text(
								record.date,
								format:
									.dateTime
									.month()
									.day()
									.hour()
									.minute()
							)
							.font(.caption)
							.foregroundStyle(
								.secondary)
							Text(
								"\(record.steps) 步 · \(playbackTime(record.duration)) · 约 \(Int(record.kilocalories.rounded())) 千卡"
							)
							.font(.subheadline)
						}.frame(
							maxWidth: .infinity,
							alignment: .leading)
						Divider()
					}
				}.padding(10)
			}
		}
	}
}
