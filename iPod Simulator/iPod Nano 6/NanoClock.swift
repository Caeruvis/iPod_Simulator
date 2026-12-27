import SwiftUI

struct AnalogFace: View {
	let date: Date
	var body: some View {
		Canvas { context, size in
			let radius = min(size.width, size.height) / 2
			let center = CGPoint(
				x: size.width / 2, y: size.height / 2)
			context.fill(
				Path(
					ellipseIn: CGRect(
						origin: .zero, size: size)),
				with: .color(.white))
			func mark(
				_ turns: Double, start: Double, end: Double,
				width: CGFloat, color: Color
			)
			{
				let radians = turns * .pi * 2
				func point(_ scale: Double) -> CGPoint
				{
					CGPoint(
						x: center.x + sin(radians)
							* radius * scale,
						y: center.y - cos(radians)
							* radius * scale)
				}
				var line = Path()
				line.move(to: point(start))
				line.addLine(to: point(end))
				context.stroke(
					line, with: .color(color),
					style: StrokeStyle(
						lineWidth: width,
						lineCap: .round))
			}
			for tick in 0 ..< 60 {
				let hour = tick.isMultiple(of: 5)
				mark(
					Double(tick) / 60,
					start: hour ? 0.86 : 0.92, end: 0.96,
					width: hour
						? radius * 0.029
						: radius * 0.013,
					color: hour ? .black : .gray)
			}
			for hour in 1 ... 12 {
				let angle = Double(hour) * .pi / 6
				let label = Text(String(hour))
					.font(
						.system(
							size: radius * 0.25,
							weight: .semibold)
					)
					.foregroundColor(.black)
				context.draw(
					label,
					at: CGPoint(
						x: center.x + radius * 0.68
							* sin(angle),
						y: center.y - radius * 0.68
							* cos(angle)))
			}
			let components = Calendar.current.dateComponents(
				[.hour, .minute, .second], from: date)
			let seconds = Double(components.second ?? 0)
			let minutes =
				Double(components.minute ?? 0) + seconds / 60
			let hours = Double(components.hour ?? 0) + minutes / 60
			mark(
				hours / 12, start: -0.07, end: 0.51,
				width: radius * 0.09, color: .black)
			mark(
				minutes / 60, start: -0.07, end: 0.72,
				width: radius * 0.06, color: .black)
			mark(
				seconds / 60, start: -0.17, end: 0.78,
				width: 1.4, color: .red)
			context.fill(
				Path(
					ellipseIn: CGRect(
						x: center.x - 2,
						y: center.y - 2, width: 4,
						height: 4)), with: .color(.red))
		}
		.aspectRatio(1, contentMode: .fit)
		.accessibilityLabel(
			date.formatted(date: .omitted, time: .standard))
	}
}

struct NanoClock: View {
	@EnvironmentObject private var nano: NanoState
	@Environment(\.nanoDrag) private var slide

	var body: some View {
		let modes = ClockMode.allCases
		let index = modes.firstIndex(of: nano.clockMode) ?? 0
		ZStack {
			NanoPanels(count: modes.count, selection: index) { i in
				switch modes[i] {
				case .local:
					NanoWatch()
				case .stopwatch:
					NanoStopwatch()
				case .timer:
					NanoCountdown()
				}
			}
			if index != 0 || slide != 0 {
				NanoDots(count: modes.count, selected: index)
					.position(x: 144, y: 278)
					.allowsHitTesting(false)
			}
		}
		.accessibilityElement(children: .contain)
		.accessibilityIdentifier("nano.clock")
	}
}

private struct NanoWatch: View {
	@EnvironmentObject private var nano: NanoState
	@Environment(\.accessibilityReduceMotion) private var reduceMotion
	@State private var selector = false
	var body: some View {
		ZStack(alignment: .bottom) {
			TimelineView(.periodic(from: .now, by: 1)) { tick in
				NanoDial(date: tick.date, face: nano.face)
			}
			.frame(width: 288, height: 288)
			.contentShape(Rectangle())
			.onTapGesture { selector.toggle() }
			.nanoHomeHold()
			.accessibilityElement(children: .ignore)
			.accessibilityLabel("时钟")
			.accessibilityValue(
				Date().formatted(
					date: .omitted, time: .shortened)
			)
			.accessibilityIdentifier("nano.dial")
			if selector {
				HStack {
					changeFace(-1)
					Spacer()
					Button {
						nano.open(.world)
					} label: {
						Text(
							"\(nano.face.rawValue + 1) / \(NanoFace.allCases.count)"
						)
						.font(
							.system(
								size: 19,
								weight: .bold)
						)
						.frame(width: 104, height: 45)
						.contentShape(Rectangle())
					}.accessibilityIdentifier("nano.world")
						.accessibilityLabel("世界时钟")
					Spacer()
					changeFace(1)
				}
				.buttonStyle(NanoPanelButton()).padding(
					.vertical, 2
				)
				.background(
					NanoGlassStrip().background(
						.black.opacity(0.9))
				)
				.background(alignment: .top) {
					LinearGradient(
						colors: [.clear, .black],
						startPoint: .top,
						endPoint: .bottom
					)
					.frame(height: 20).offset(y: -20)
					.allowsHitTesting(false)
				}
				.shadow(color: .black, radius: 1, y: 1)
				.transition(.opacity)
			}
		}
		.animation(
			reduceMotion ? nil : .easeOut(duration: 0.16),
			value: selector
		)
		.task(id: selector ? nano.face.rawValue : -1) {
			guard selector else {
				return
			}
			do {
				try await Task.sleep(for: .seconds(4))
				if !Task.isCancelled {
					selector = false
				}
			} catch {}
		}
	}

	private func changeFace(_ step: Int) -> some View
	{
		let faces = NanoFace.allCases
		return Button {
			nano.face =
				faces[
					(nano.face.rawValue + step + faces.count)
						% faces.count]
		} label: {
			Image(
				systemName: step > 0
					? "arrowshape.right.fill"
					: "arrowshape.left.fill"
			)
			.font(.system(size: 26)).frame(width: 59, height: 50)
			.contentShape(Rectangle())
		}
		.accessibilityLabel(step > 0 ? "下一个盘面" : "上一个盘面")
		.accessibilityIdentifier(
			step > 0 ? "nano.face.next" : "nano.face.previous")
	}
}

struct NanoWorld: View {
	private let zones = [
		("北京", "Asia/Shanghai"), ("东京", "Asia/Tokyo"),
		("伦敦", "Europe/London"), ("纽约", "America/New_York"),
		("悉尼", "Australia/Sydney"), ("巴黎", "Europe/Paris")
	]

	var body: some View {
		TimelineView(.everyMinute) { tick in
			ScrollView {
				VStack(spacing: 0) {
					Color.clear.frame(height: 0).id(
						"nano.top")
					ForEach(zones, id: \.1) {
						city, identifier in
						if let zone = TimeZone(
							identifier: identifier) {
							HStack {
								Text(city)
									.bold()
								Spacer()
								Text(
									WorldClock
										.display(
											tick
												.date,
											in:
												zone
										)
								)
								.monospacedDigit()
								.accessibilityIdentifier(
									"nano.zone."
										+ identifier
								)
							}.font(
								.system(
									size: 21
								)
							).frame(height: 64)
								.padding(
									.horizontal,
									12)
							Divider()
						}
					}
				}
			}
		}
	}
}

private struct NanoStopwatch: View {
	@EnvironmentObject private var nano: NanoState
	@Environment(\.nanoActive) private var active
	var body: some View {
		let going = nano.stopwatch.start != nil
		let refresh = active && nano.clockMode == .stopwatch && going
		VStack(spacing: 0) {
			TimelineView(
				.animation(
					minimumInterval: 1 / 30,
					paused: !refresh)
			) { tick in
				let watch = nano.stopwatch
				let elapsed = watch.seconds(at: tick.date)
				let split = watch.splits.last ?? 0
				NanoDigits(
					title: elapsed == 0 ? "秒表" : "",
					seconds: elapsed,
					identifier: "nano.stopwatch"
				)
				.overlay(alignment: .top) {
					if elapsed > 0 {
						HStack {
							Text(
								"第 \(watch.splits.count + 1) 圈"
							)
							Spacer()
							Text(
								lapTime(
									elapsed
										- split
								))
							Button {
								nano.open(.laps)
							} label: {
								Image(
									systemName:
										"list.bullet.circle.fill"
								).font(
									.system(
										size:
											25
									)
								)
								.frame(
									width:
										38,
									height:
										38
								).contentShape(
									Rectangle()
								)
							}
							.buttonStyle(
								NanoPanelButton()
							)
							.accessibilityIdentifier(
								"nano.stopwatch.list"
							)
							.accessibilityLabel(
								"单圈成绩")
						}
						.font(
							.system(
								size: 19,
								weight:
									.semibold
							)
						).monospacedDigit()
						.padding(.leading, 13).padding(
							.trailing, 4)
					}
				}
			}.nanoHomeHold()
			HStack(spacing: 13) {
				NanoTimerButton(
					running: going,
					identifier: "nano.stopwatch.toggle"
				) { nano.stopwatch.toggle(at: .now) }
				Button(going ? "圈数" : "复位") {
					if going {
						nano.stopwatch.mark(at: .now)
					} else {
						nano.stopwatch = Stopwatch()
					}
				}
				.buttonStyle(NanoGlassButton(tint: .gray))
				.disabled(
					!going
						&& nano.stopwatch.accumulated
							== 0
				)
				.accessibilityIdentifier("nano.stopwatch.lap")
			}.padding(.horizontal, 11).padding(.top, 12).padding(
				.bottom, 27
			)
			.background(NanoClockBase())
		}
	}
}

private func lapTime(_ seconds: TimeInterval) -> String
{
	playbackTime(seconds, padMinutes: true)
		+ String(format: ".%02d", Int(seconds * 100) % 100)
}

struct NanoLaps: View {
	@EnvironmentObject private var nano: NanoState

	var body: some View {
		let watch = nano.stopwatch
		if watch.splits.isEmpty {
			Text("暂无单圈成绩").foregroundStyle(.secondary)
		} else {
			ScrollView {
				LazyVStack(spacing: 0) {
					Color.clear.frame(height: 0).id(
						"nano.top")
					ForEach(
						watch.splits.indices.reversed(),
						id: \.self
					) { n in
						HStack {
							Text("第 \(n + 1) 圈")
							Spacer()
							Text(
								lapTime(
									watch
										.lap(
											n
										)
								)
							).monospacedDigit()
						}.font(
							.system(
								size: 21,
								weight: .bold)
						)
						.padding(.horizontal, 12).frame(
							height: 64
						)
						.accessibilityElement(
							children: .combine
						)
						.accessibilityIdentifier(
							"nano.lap.\(n)")
						Divider()
					}
				}
			}
		}
	}
}

private struct NanoCountdown: View {
	@EnvironmentObject private var nano: NanoState
	@Environment(\.nanoActive) private var active
	var body: some View {
		let going = nano.countdown.deadline != nil
		VStack(spacing: 0) {
			if going
				|| nano.countdown.remaining
					!= nano.countdown.duration {
				let refresh =
					going && active
					&& nano.clockMode == .timer
				TimelineView(
					.animation(
						minimumInterval: 1 / 30,
						paused: !refresh)
				) { tick in
					NanoDigits(
						title: "计时器",
						seconds: nano.countdown.seconds(
							at: tick.date),
						identifier: "nano.countdown")
				}.nanoHomeHold()
			} else {
				VStack(spacing: 0) {
					Text("计时器").foregroundStyle(.gray).font(
						.system(size: 18, weight: .bold)
					)
					.padding(.top, 6).nanoHomeHold()
					HStack(spacing: 0) {
						wheel(
							unit: 3600, label: "时",
							count: 100)
						wheel(unit: 60, label: "分")
						wheel(unit: 1, label: "秒")
					}
					.frame(width: 288, height: 166)
					.background(
						LinearGradient(
							colors: [
								.black,
								Color(
									white:
										0.29
								),
								Color(
									white:
										0.16
								), .black
							], startPoint: .top,
							endPoint: .bottom)
					)
					.overlay {
						HStack(spacing: 0) {
							Spacer()
							Rectangle().fill(.black)
								.frame(width: 3)
							Spacer()
							Rectangle().fill(.black)
								.frame(width: 3)
							Spacer()
						}.allowsHitTesting(false)
					}
					.clipped()
				}.frame(height: 201)
			}
			HStack(spacing: 13) {
				NanoTimerButton(
					running: going,
					identifier: "nano.timer.toggle"
				) { nano.toggleTimer() }
				if !going
					&& nano.countdown.remaining
						!= nano.countdown.duration {
					Button("复位", action: nano.resetTimer)
						.buttonStyle(
							NanoGlassButton(
								tint: .gray))
				}
			}.frame(
				width: going
					|| nano.countdown.remaining
						== nano.countdown.duration
					? 140 : 265
			)
			.padding(.top, 12).padding(.bottom, 27)
			.frame(maxWidth: .infinity).background(NanoClockBase())
		}
	}

	private func wheel(unit: Int, label: String, count: Int = 60)
		-> some View
	{
		let part = Binding<Int>(
			get: { Int(nano.countdown.duration) / unit % count },
			set: { value in
				let current = Int(nano.countdown.duration)
				let old = current / unit % count
				nano.countdown.set(
					Double(current + (value - old) * unit))
			})
		return Picker(label, selection: part) {
			ForEach(0 ..< count, id: \.self) { value in
				Text(String(format: "%02d", value) + label)
					.font(.system(size: 25, weight: .bold))
					.foregroundStyle(.white).tag(value)
			}
		}.pickerStyle(.wheel).frame(width: 96, height: 156).clipped()
			.accessibilityIdentifier("nano.timer.\(unit)")
	}
}

private struct NanoTimerButton: View {
	let running: Bool
	let identifier: String
	let action: () -> Void
	var body: some View {
		Button(running ? "停止" : "开始", action: action)
			.buttonStyle(
				NanoGlassButton(
					tint: running
						? Color(
							red: 0.84, green: 0.06,
							blue: 0.02)
						: Color(
							red: 0.13, green: 0.65,
							blue: 0.05))
			)
			.accessibilityIdentifier(identifier)
	}
}

private struct NanoClockBase: View {
	var body: some View {
		LinearGradient(
			colors: [Color(white: 0.28), Color(white: 0.10)],
			startPoint: .top, endPoint: .bottom)
	}
}

private struct NanoDigits: View {
	let title: String
	let seconds: Double
	let identifier: String

	private var digits: some View {
		HStack(alignment: .firstTextBaseline, spacing: 1) {
			Text(playbackTime(seconds, padMinutes: true))
				.font(.system(size: 88, weight: .bold))
				.tracking(-6)
			Text(String(format: ".%02d", Int(seconds * 100) % 100))
				.font(.system(size: 26, weight: .bold))
		}.monospacedDigit().minimumScaleFactor(0.65).lineLimit(1)
			.foregroundStyle(
				LinearGradient(
					colors: [.white, Color(white: 0.74)],
					startPoint: .top, endPoint: .bottom)
			)
			.frame(width: 275)
	}
	var body: some View {
		ZStack {
			RadialGradient(
				colors: [
					Color(
						red: 0.22, green: 0.33,
						blue: 0.42), Color(white: 0.09)
				],
				center: .bottom, startRadius: 60, endRadius: 230
			)
			digits.scaleEffect(y: -1)
				.mask(
					LinearGradient(
						colors: [
							.white.opacity(0.22),
							.clear
						], startPoint: .top,
						endPoint: .center)
				)
				.offset(y: 90).accessibilityHidden(true)
			digits.shadow(radius: 3, y: 2).offset(y: 15)
				.accessibilityElement(children: .ignore)
				.accessibilityLabel(
					playbackTime(seconds)
						+ String(
							format: ".%02d",
							Int(seconds * 100) % 100
						)
				)
				.accessibilityIdentifier(identifier)
			Text(title).font(.system(size: 18, weight: .semibold))
				.foregroundStyle(.gray)
				.position(x: 144, y: 18)
		}.frame(height: 201).clipped().contentShape(Rectangle())
	}
}
