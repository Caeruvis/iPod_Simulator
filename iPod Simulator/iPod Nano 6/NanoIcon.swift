import SwiftUI

/// Artwork is drawn at the icon's own scale. The clock is a live face.
struct NanoIcon: View {
	let app: NanoApp
	private static let tile = RoundedRectangle(
		cornerRadius: 15, style: .circular)

	var body: some View {
		ZStack {
			LinearGradient(
				colors: palette, startPoint: .top,
				endPoint: .bottom)
			Ellipse()
				.fill(
					LinearGradient(
						colors: [
							.white.opacity(0.68),
							.white.opacity(0.06)
						],
						startPoint: .top,
						endPoint: .bottom)
				)
				.frame(width: 139, height: 69).offset(y: -32)
			illustration
		}
		.frame(width: 80, height: 80)
		.clipShape(Self.tile)
		.overlay(
			Self.tile.strokeBorder(
				.white.opacity(0.37), lineWidth: 1)
		)
		.shadow(color: .black.opacity(0.52), radius: 2.5, y: 3)
		.accessibilityHidden(true)
	}

	@ViewBuilder private var illustration: some View {
		switch app {
		case .music:
			// Two joined notes on the orange tile.
			PairedNotes()
				.fill(
					LinearGradient(
						colors: [
							Color(
								red: 0.58,
								green: 0.12,
								blue: 0.02),
							Color(
								red: 0.33,
								green: 0.045,
								blue: 0.01)
						], startPoint: .top,
						endPoint: .bottom)
				)
				.frame(width: 40, height: 54)
				.shadow(
					color: .yellow.opacity(0.75),
					radius: 0.6, y: 1)
		case .playing:
			HStack(spacing: 2) {
				NanoSkipGlyph().frame(width: 16, height: 13)
					.scaleEffect(x: -1, y: 1)
				Image(systemName: "play.fill").font(
					.system(size: 26))
				NanoSkipGlyph().frame(width: 16, height: 13)
			}
			.font(.system(size: 16, weight: .bold))
			.foregroundStyle(.black.opacity(0.88))
			.shadow(color: .white.opacity(0.6), radius: 0.5, y: 1)
		case .clock:
			TimelineView(.periodic(from: .now, by: 1)) { tick in
				AnalogFace(date: tick.date).padding(5)
			}
		case .photos:
			sunflower
		case .radio:
			dial.frame(width: 80, height: 80).overlay(
				Self.tile.strokeBorder(
					LinearGradient(
						colors: [
							.white, .gray, .white,
							.gray
						], startPoint: .topLeading,
						endPoint: .bottomTrailing),
					lineWidth: 3.4))
		case .settings:
			symbol("gearshape.fill", ink: Color(white: 0.21))
		case .fitness:
			symbol("figure.run")
		case .genius:
			symbol("atom")
		case .podcasts:
			ZStack {
				let ink = Color(
					red: 0.22, green: 0.06, blue: 0.42)
				ForEach([23.0, 41, 61], id: \.self) { size in
					Circle().stroke(
						ink.opacity(0.8), lineWidth: 2.8
					)
					.frame(width: size, height: size)
					.offset(y: -6)
				}
				Capsule().fill(ink).frame(width: 14, height: 31)
					.offset(y: 16)
				Circle().fill(ink).frame(width: 14, height: 14)
					.offset(y: -6)
			}
		case .memos:
			symbol("mic.fill", ink: .white)
		}
	}

	private func symbol(_ name: String, ink: Color = .white) -> some View
	{
		Image(systemName: name)
			.font(.system(size: 45, weight: .medium))
			.foregroundStyle(ink)
			.shadow(color: .black.opacity(0.4), radius: 1, y: 1.5)
	}

	private var sunflower: some View {
		ZStack {
			Capsule().fill(
				Color(red: 0.28, green: 0.49, blue: 0.05)
			)
			.frame(width: 5, height: 38)
			.rotationEffect(.degrees(10)).offset(x: -4, y: 34)
			ForEach(0 ..< 26, id: \.self) { index in
				Ellipse()
					.fill(
						LinearGradient(
							colors: [
								.yellow,
								.orange, .brown
							],
							startPoint: .top,
							endPoint: .bottom)
					)
					.overlay(
						Ellipse().stroke(
							.orange.opacity(0.6),
							lineWidth: 0.6)
					)
					.frame(
						width: 7.6,
						height: index.isMultiple(of: 2)
							? 23 : 18
					)
					.offset(y: -22)
					.rotationEffect(
						.degrees(
							360 * Double(index) / 26
						))
			}
			Circle()
				.fill(
					RadialGradient(
						colors: [
							Color(
								red: 0.17,
								green: 0.09,
								blue: 0.025),
							Color(
								red: 0.47,
								green: 0.19,
								blue: 0.02)
						], center: .center,
						startRadius: 7, endRadius: 16)
				)
				.frame(width: 31, height: 31)
				.overlay(seedSpiral)
		}.offset(y: -4)
	}

	// Phyllotaxis, drawn once at icon size without a view per seed.
	private var seedSpiral: some View {
		Canvas { context, size in
			let angle = Double.pi * (3 - sqrt(5))
			var seeds = Path()
			for number in 1 ... 89 {
				let theta = angle * Double(number)
				let distance = sqrt(Double(number)) * 1.43
				let x = size.width / 2 + distance * cos(theta)
				let y = size.height / 2 + distance * sin(theta)
				seeds.addEllipse(
					in: CGRect(
						x: x - 0.65, y: y - 0.65,
						width: 1.3, height: 1.3))
			}
			context.fill(seeds, with: .color(.yellow.opacity(0.46)))
		}
	}

	private var dial: some View {
		ZStack {
			HStack(spacing: 12) {
				ForEach(0 ..< 5, id: \.self) { index in
					Rectangle().fill(.white).frame(
						width: 1.5,
						height: index.isMultiple(of: 2)
							? 30 : 15)
				}
			}
			Rectangle().fill(
				LinearGradient(
					colors: [.red, .orange, .red],
					startPoint: .leading,
					endPoint: .trailing)
			).frame(width: 4, height: 73).shadow(
				color: .red, radius: 3)
		}
	}

	private var palette: [Color] {
		switch app {
		case .music:
			[
				Color(red: 1, green: 0.66, blue: 0.16),
				Color(red: 0.99, green: 0.47, blue: 0),
				Color(red: 1, green: 0.73, blue: 0)
			]
		case .playing:
			[.white, Color(white: 0.68), Color(white: 0.33)]
		case .clock, .radio:
			[Color(white: 0.19), .black]
		case .photos:
			[
				.cyan, .white,
				Color(red: 0.55, green: 0.82, blue: 0.93)
			]
		case .settings:
			[Color(white: 0.9), Color(white: 0.47)]
		case .fitness:
			[
				.red, Color(red: 0.84, green: 0.08, blue: 0.01),
				.orange
			]
		case .genius:
			[.cyan, .indigo]
		case .podcasts:
			[Color(red: 0.86, green: 0.64, blue: 1), .purple]
		case .memos:
			[.blue, .indigo, .cyan]
		}
	}
}

struct PairedNotes: Shape {
	func path(in rect: CGRect) -> Path
	{
		var path = Path()
		let w = rect.width
		let h = rect.height
		path.move(to: CGPoint(x: 0.31 * w, y: 0.19 * h))
		path.addLine(to: CGPoint(x: w, y: 0))
		path.addLine(to: CGPoint(x: w, y: 0.20 * h))
		path.addLine(to: CGPoint(x: 0.31 * w, y: 0.39 * h))
		path.closeSubpath()
		for offset in [
			CGPoint(x: 0, y: 0.19 * h), CGPoint(x: 0.62 * w, y: 0)
		] {
			path.addRect(
				CGRect(
					x: offset.x + 0.31 * w,
					y: offset.y + 0.16 * h, width: 0.07 * w,
					height: 0.52 * h))
			let center = CGAffineTransform(
				translationX: offset.x + w * 0.19,
				y: offset.y + h * 0.67)
			path.addEllipse(
				in: CGRect(
					x: -0.19 * w, y: -0.13 * h,
					width: 0.38 * w, height: 0.26 * h),
				transform: center.rotated(by: -0.32))
		}
		return path
	}
}
