import SwiftUI

struct NanoDial: View {
	let date: Date
	let face: NanoFace

	var body: some View {
		let parts = Calendar.current.dateComponents(
			[.weekday, .month, .day, .hour, .minute, .second],
			from: date)
		switch face {
		case .chronograph, .square:
			NanoInstrument(
				date: parts, chrono: face == .chronograph)
		case .classic:
			AnalogFace(date: date).padding(7)
		case .digital:
			VStack(spacing: 4) {
				Text(
					date.formatted(
						.dateTime.month(.wide).day()
							.weekday())
				)
				.font(.system(size: 21, weight: .medium))
				.foregroundStyle(.secondary)
				Text(
					String(
						format: "%02d:%02d",
						parts.hour ?? 0,
						parts.minute ?? 0)
				)
				.font(
					.system(
						size: 91, weight: .thin,
						design: .rounded)
				).tracking(-6)
				Text(String(format: "%02d", parts.second ?? 0))
					.font(.system(size: 40, weight: .light))
					.foregroundStyle(.orange)
			}.monospacedDigit().shadow(
				color: .orange.opacity(0.5), radius: 6)
		case .matrix:
			VStack(spacing: 16) {
				Text(
					String(
						format: "%02d–%02d",
						parts.month ?? 0, parts.day ?? 0
					)
				)
				.font(
					.system(
						size: 38, weight: .bold,
						design: .monospaced))
				Text(
					String(
						format: "%02d:%02d",
						parts.hour ?? 0,
						parts.minute ?? 0)
				)
				.font(
					.system(
						size: 90, weight: .bold,
						design: .monospaced)
				).tracking(-5)
				Text(String(format: ":%02d", parts.second ?? 0))
					.font(
						.system(
							size: 39, weight: .bold,
							design: .monospaced))
			}.foregroundStyle(
				Color(red: 0.77, green: 0.91, blue: 1)
			).mask(dotMatrix)
		}
	}

	private var dotMatrix: some View {
		Canvas { context, size in
			var dots = Path()
			for y in stride(from: 0.0, to: size.height, by: 3.4) {
				for x in stride(
					from: 0.0, to: size.width, by: 3.4) {
					dots.addRect(
						CGRect(
							x: x, y: y, width: 2.8,
							height: 2.8))
				}
			}
			context.fill(dots, with: .color(.white))
		}
	}
}

private struct NanoInstrument: View {
	let date: DateComponents
	let chrono: Bool
	private let center = CGPoint(x: 144, y: 144)

	var body: some View {
		Canvas { context, size in
			let dark = Color(white: 0.055)
			let silver = Color(white: 0.88)
			let radius = size.width / 2
			context.fill(
				Path(CGRect(origin: .zero, size: size)),
				with: .radialGradient(
					Gradient(colors: [
						Color(white: 0.22), dark,
						.black
					]),
					center: center, startRadius: 10,
					endRadius: 194))
			if chrono {
				for r in stride(from: 5.0, to: 202.0, by: 3.0) {
					context.stroke(
						circle(center, r),
						with: .color(
							.white.opacity(0.048)),
						lineWidth: 0.9)
				}
				context.stroke(
					circle(center, 135),
					with: .color(.black), lineWidth: 20)
				context.stroke(
					circle(center, 123),
					with: .color(.gray.opacity(0.44)),
					lineWidth: 1.2)
				subdial(
					&context, at: CGPoint(x: 56, y: 144),
					value: date.weekday ?? 1, divisions: 7,
					labels: [
						"日", "一", "二", "三", "四", "五",
						"六"
					])
				subdial(
					&context, at: CGPoint(x: 233, y: 144),
					value: date.month ?? 1, divisions: 12,
					labels: ["12", "3", "6", "9"])
				subdial(
					&context, at: CGPoint(x: 144, y: 226),
					value: date.second ?? 0, divisions: 60,
					labels: ["60", "15", "30", "45"])
				var window = Path()
				window.move(to: CGPoint(x: 102, y: 43))
				window.addQuadCurve(
					to: CGPoint(x: 186, y: 43),
					control: CGPoint(x: 144, y: 26))
				window.addLine(to: CGPoint(x: 170, y: 84))
				window.addQuadCurve(
					to: CGPoint(x: 118, y: 84),
					control: CGPoint(x: 144, y: 74))
				window.closeSubpath()
				context.fill(
					window,
					with: .radialGradient(
						Gradient(colors: [
							.init(white: 0.2),
							.black
						]),
						center: .init(x: 144, y: 57),
						startRadius: 5, endRadius: 44))
				context.stroke(
					window, with: .color(.black),
					lineWidth: 5)
				context.stroke(
					window, with: .color(silver),
					lineWidth: 1.5)
				context.draw(
					Text("\(date.day ?? 1)").font(
						.system(size: 26, weight: .bold)
					).foregroundColor(.white),
					at: CGPoint(x: 144, y: 56))
			}
			for i in 0 ..< 60 {
				let t = Double(i) / 60
				let major = i.isMultiple(of: 5)
				let extent =
					chrono
					? radius
					: 132
						/ max(
							abs(sin(2 * .pi * t)),
							abs(cos(2 * .pi * t)))
				if chrono && major && i.isMultiple(of: 15) {
					var marker = Path()
					marker.move(
						to: point(
							center, t - 0.009,
							extent - 4))
					marker.addLine(
						to: point(
							center, t, extent - 24))
					marker.addLine(
						to: point(
							center, t + 0.009,
							extent - 4))
					marker.closeSubpath()
					context.fill(
						marker, with: .color(silver))
					needle(
						&context, center, t,
						extent - 24, extent - 4, 1.3,
						.black)
				} else {
					needle(
						&context, center, t,
						extent - (major ? 13 : 6),
						extent - 2, major ? 4 : 1.3,
						major ? .white : .gray)
				}
				if major
					&& (chrono
						? !i.isMultiple(of: 15)
						: i.isMultiple(of: 15)) {
					let n =
						chrono
						? (i == 0
							? "60"
							: String(
								format: "%02d",
								i))
						: String(i == 0 ? 12 : i / 5)
					let label = Text(n).font(
						.system(
							size: chrono ? 13 : 34,
							weight: .bold)
					).foregroundColor(.white)
					context.draw(
						label,
						at: point(
							center, t,
							chrono ? 112 : 96))
				}
			}
			if !chrono {
				let stamp =
					"周"
					+ String(
						"日一二三四五六".dropFirst(
							max(
								0,
								(date.weekday
									?? 1)
									- 1)
						).prefix(1))
				context.draw(
					Text(stamp + "  \(date.day ?? 1)").font(
						.system(size: 16, weight: .bold)
					)
					.foregroundColor(.white),
					at: CGPoint(x: 144, y: 204))
			}
			let seconds = Double(date.second ?? 0)
			let minutes = Double(date.minute ?? 0) + seconds / 60
			let hours = Double(date.hour ?? 0) + minutes / 60
			for (angle, length, width) in [
				(hours / 12, 77.0, 12.0),
				(minutes / 60, 111.0, 8.0)
			] {
				if chrono {
					var hand = Path()
					hand.move(to: point(center, angle, -25))
					hand.addLine(
						to: point(
							center, angle - 0.25,
							width * 0.7))
					hand.addLine(
						to: point(center, angle, length)
					)
					hand.addLine(
						to: point(
							center, angle + 0.25,
							width * 0.7))
					hand.closeSubpath()
					context.stroke(
						hand, with: .color(.black),
						lineWidth: 2)
					context.fill(hand, with: .color(.white))
					needle(
						&context, center, angle, 4,
						length * 0.62, width * 0.42,
						.init(white: 0.18))
				} else {
					needle(
						&context, center, angle, -8,
						length, width + 3, .black)
					needle(
						&context, center, angle, -8,
						length, width, silver)
				}
			}
			context.fill(circle(center, 8), with: .color(silver))
			if !chrono {
				needle(
					&context, center, seconds / 60, -23,
					123, 2, .red)
			}
			context.fill(
				circle(center, 4),
				with: .color(chrono ? .black : .red))
		}
	}

	private func subdial(
		_ context: inout GraphicsContext, at p: CGPoint, value: Int,
		divisions: Int, labels: [String]
	)
	{
		context.fill(circle(p, 41), with: .color(.black))
		let gradient = Gradient(colors: [.gray, .white, .gray])
		context.fill(
			circle(p, 37),
			with: .radialGradient(
				gradient, center: p, startRadius: 0,
				endRadius: 45))
		context.stroke(
			circle(p, 40), with: .color(.init(white: 0.26)),
			lineWidth: 7)
		context.stroke(
			circle(p, 44), with: .color(.init(white: 0.8)),
			lineWidth: 1.3)
		for i in 0 ..< 40 {
			needle(
				&context, p, Double(i) / 40, 38, 41, 1,
				.init(white: 0.16))
		}
		for i in labels.indices {
			let label = Text(labels[i]).font(
				.system(size: 11, weight: .bold)
			).foregroundColor(.black)
			context.draw(
				label,
				at: point(
					p, Double(i) / Double(labels.count), 27)
			)
		}
		let angle =
			Double(divisions == 7 ? value - 1 : value)
			/ Double(divisions)
		needle(&context, p, angle, -6, 20, 3, .red)
		context.fill(circle(p, 3), with: .color(.red))
	}

	private func point(_ center: CGPoint, _ t: Double, _ r: CGFloat)
		-> CGPoint
	{
		CGPoint(
			x: center.x + r * sin(t * 2 * .pi),
			y: center.y - r * cos(t * 2 * .pi))
	}
	private func needle(
		_ context: inout GraphicsContext, _ center: CGPoint,
		_ t: Double, _ start: CGFloat,
		_ end: CGFloat, _ width: CGFloat, _ color: Color
	)
	{
		var path = Path()
		path.move(to: point(center, t, start))
		path.addLine(to: point(center, t, end))
		context.stroke(
			path, with: .color(color),
			style: StrokeStyle(lineWidth: width, lineCap: .round))
	}
	private func circle(_ center: CGPoint, _ radius: CGFloat) -> Path
	{
		Path(
			ellipseIn: CGRect(
				x: center.x - radius, y: center.y - radius,
				width: 2 * radius, height: 2 * radius))
	}
}
