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
	private let zones = [
		("北京", "Asia/Shanghai"), ("东京", "Asia/Tokyo"),
		("伦敦", "Europe/London"), ("纽约", "America/New_York"),
		("悉尼", "Australia/Sydney"), ("巴黎", "Europe/Paris")
	]

	var body: some View {
		VStack(spacing: 4) {
			Picker("时钟", selection: $nano.clockMode) {
				ForEach(ClockMode.allCases, id: \.self) {
					mode in Text(mode.rawValue).tag(mode)
				}
			}
			.pickerStyle(.segmented).padding(.horizontal, 6)
			.frame(height: 35)
			TimelineView(
				.periodic(
					from: .now,
					by: nano.clockMode == .stopwatch
						? 0.06 : 1)
			) { tick in
				switch nano.clockMode {
				case .local:
					local(tick.date)
				case .world:
					world(tick.date)
				case .stopwatch:
					stopwatch(tick.date)
				case .timer:
					countdown(tick.date)
				}
			}.frame(maxWidth: .infinity, maxHeight: .infinity)
		}.padding(.top, 4)
	}

	private func local(_ date: Date) -> some View
	{
		VStack(spacing: 8) {
			AnalogFace(date: date).frame(width: 148, height: 148)
			Text(
				date.formatted(
					date: .abbreviated, time: .standard)
			)
			.font(
				.system(size: 13, weight: .medium)
					.monospacedDigit())
		}
	}

	private func world(_ date: Date) -> some View
	{
		ScrollView {
			VStack(spacing: 0) {
				ForEach(zones, id: \.1) { city, identifier in
					if let zone = TimeZone(
						identifier: identifier) {
						HStack {
							Text(city)
							Spacer()
							Text(
								WorldClock
									.display(
										date,
										in:
											zone
									)
							)
							.monospacedDigit()
							.accessibilityIdentifier(
								"nano.zone."
									+ identifier
							)
						}.frame(height: 40).padding(
							.horizontal, 16)
						Divider()
					}
				}
			}
		}
	}

	private func stopwatch(_ date: Date) -> some View
	{
		let seconds = nano.stopwatch.seconds(at: date)
		return VStack(spacing: 22) {
			Text(
				playbackTime(seconds)
					+ String(
						format: ".%02d",
						Int(seconds * 100) % 100)
			)
			.font(
				.system(size: 42, weight: .light)
					.monospacedDigit()
			)
			.accessibilityIdentifier("nano.stopwatch")
			HStack(spacing: 24) {
				Button("复位") { nano.stopwatch = Stopwatch() }
				Button(
					nano.stopwatch.start == nil
						? "开始" : "暂停"
				) { nano.stopwatch.toggle(at: .now) }
				.accessibilityIdentifier(
					"nano.stopwatch.toggle"
				)
				.tint(
					nano.stopwatch.start == nil
						? .green : .orange)
			}.buttonStyle(.bordered)
		}
	}

	private func countdown(_ date: Date) -> some View
	{
		VStack(spacing: 12) {
			Text(
				playbackTime(
					ceil(nano.countdown.seconds(at: date)))
			)
			.font(
				.system(size: 42, weight: .light)
					.monospacedDigit()
			)
			.accessibilityIdentifier("nano.countdown")
			HStack {
				Button("−1 分") {
					nano.countdown.set(
						nano.countdown.remaining - 60)
				}
				.accessibilityIdentifier("nano.timer.less")
				Button("+10 秒") {
					nano.countdown.set(
						nano.countdown.remaining + 10)
				}
				Button("+1 分") {
					nano.countdown.set(
						nano.countdown.remaining + 60)
				}
			}.font(.footnote).disabled(
				nano.countdown.deadline != nil)
			HStack(spacing: 24) {
				Button("复位", action: nano.resetTimer)
				Button(
					nano.countdown.deadline == nil
						? "开始" : "暂停",
					action: nano.toggleTimer
				)
				.accessibilityIdentifier("nano.timer.toggle")
				.tint(
					nano.countdown.deadline == nil
						? .green : .orange)
			}.buttonStyle(.bordered)
		}
	}
}
