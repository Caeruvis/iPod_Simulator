import SwiftUI

extension View {
	func nanoHomeHold() -> some View
	{
		modifier(NanoHomeHold())
	}
}

private struct NanoHomeHold: ViewModifier {
	@EnvironmentObject private var nano: NanoState
	func body(content: Content) -> some View
	{
		content.onLongPressGesture(
			minimumDuration: 0.65, maximumDistance: 12
		) { nano.home() }
	}
}

struct NanoSilverBar: View {
	var body: some View {
		LinearGradient(
			colors: [
				Color(white: 0.97), Color(white: 0.83),
				Color(white: 0.7)
			],
			startPoint: .top, endPoint: .bottom
		)
		.overlay(alignment: .bottom) {
			Color(white: 0.43).frame(height: 1)
		}
	}
}

struct NanoGlass: View {
	var tint = Color(red: 0.19, green: 0.37, blue: 0.61)
	var body: some View {
		let shape = RoundedRectangle(cornerRadius: 8, style: .circular)
		shape.fill(tint)
			.overlay {
				LinearGradient(
					stops: [
						.init(
							color: .white.opacity(
								0.53),
							location: 0),
						.init(
							color: .white.opacity(
								0.15),
							location: 0.49),
						.init(
							color: .black.opacity(
								0.13),
							location: 0.51),
						.init(
							color: .clear,
							location: 1)
					], startPoint: .top, endPoint: .bottom
				).clipShape(shape)
			}
			.overlay(
				shape.strokeBorder(
					.black.opacity(0.54), lineWidth: 1.5)
			)
			.overlay(
				shape.inset(by: 2).strokeBorder(
					.white.opacity(0.36), lineWidth: 1))
	}
}

/// A swipe temporarily disables taps without dimming the sliding controls.
struct NanoPanelButton: ButtonStyle {
	func makeBody(configuration: Configuration) -> some View
	{
		configuration.label.brightness(
			configuration.isPressed ? -0.12 : 0)
	}
}

struct NanoGlassButton: ButtonStyle {
	var tint: Color
	func makeBody(configuration: Configuration) -> some View
	{
		configuration.label
			.font(.system(size: 21, weight: .bold))
			.foregroundStyle(.white)
			.shadow(color: .black.opacity(0.8), radius: 1, y: -1)
			.frame(maxWidth: .infinity, minHeight: 48)
			.background(NanoGlass(tint: tint))
			.brightness(configuration.isPressed ? -0.2 : 0)
	}
}

struct NanoGlassStrip: View {
	var body: some View {
		LinearGradient(
			stops: [
				.init(color: .white.opacity(0.55), location: 0),
				.init(
					color: Color(white: 0.34).opacity(0.66),
					location: 0.5),
				.init(
					color: .black.opacity(0.55),
					location: 0.51),
				.init(
					color: Color(white: 0.18).opacity(0.77),
					location: 1)
			], startPoint: .top, endPoint: .bottom
		)
		.overlay(alignment: .top) {
			Color.white.opacity(0.5).frame(height: 1)
		}
	}
}

struct NanoDots: View {
	let count: Int
	let selected: Int
	var home = false
	var body: some View {
		HStack(spacing: 8) {
			ForEach(0 ..< count, id: \.self) { i in
				Circle()
					.fill(
						i == selected
							? Color.white
							: home
								? .black
									.opacity(
										0.33
									)
								: .white
									.opacity(
										0.35
									)
					)
					.frame(width: 9, height: 9)
			}
		}
		.shadow(color: .black.opacity(0.44), radius: 0.6, y: 1)
		.accessibilityElement(children: .ignore)
		.accessibilityLabel("第 \(selected + 1) 页，共 \(count) 页")
		.accessibilityIdentifier("nano.page")
	}
}

struct NanoPanels<Content: View>: View {
	@Environment(\.nanoDrag) private var offset
	let count: Int
	let selection: Int
	@ViewBuilder var content: (Int) -> Content

	var body: some View {
		let side = NanoInterface.canvas
		let first = min(count, max(0, selection - 1))
		let range = first ..< max(first, min(selection + 2, count))
		ZStack {
			ForEach(range, id: \.self) { index in
				content(index)
					.frame(width: side, height: side)
					.clipped()
					.contentShape(Rectangle())
					.allowsHitTesting(index == selection)
					.accessibilityElement(
						children: index == selection
							? .contain : .ignore
					)
					.accessibilityHidden(
						true,
						isEnabled: index != selection
					)
					.offset(
						x: CGFloat(index - selection)
							* side + offset
					)
					.transition(.identity)
			}
		}.frame(width: side, height: side).clipped()
	}
}

struct NanoMetalIcon: View {
	let name: String
	var size: CGFloat = 36
	var active = false
	var body: some View {
		let palette =
			active
			? [Color.white, .cyan, .blue]
			: [
				.init(white: 0.98), .init(white: 0.82),
				.init(white: 0.63), .init(white: 0.88)
			]
		Group {
			if name == "forward.end.fill"
				|| name == "backward.end.fill" {
				NanoSkipGlyph().scaleEffect(
					x: name == "forward.end.fill" ? 1 : -1,
					y: 1
				)
				.frame(width: size, height: size * 0.8)
			} else {
				Image(systemName: name).resizable()
					.scaledToFit()
			}
		}
		.foregroundStyle(
			LinearGradient(
				colors: palette, startPoint: .top,
				endPoint: .bottom)
		)
		.frame(width: size, height: size)
		.shadow(color: .black.opacity(0.94), radius: 1.4, y: 2)
	}
}

struct NanoMeter: View {
	let fraction: Double
	var thumb = true
	var body: some View {
		GeometryReader { bounds in
		  let width = bounds.size.width
		  let fill = min(1, max(0, fraction)) * width
		  ZStack(alignment: .leading) {
		    ZStack(alignment: .leading) {
		      Color(white: 0.85)
		      Color(red: 0.24, green: 0.55, blue: 0.92).frame(width: fill)
		      LinearGradient(
		        colors: [.black.opacity(0.38), .clear, .white.opacity(0.82)],
		        startPoint: .top, endPoint: .bottom)
		    }
		    .frame(height: 12).clipShape(Capsule())
		    .overlay(Capsule().strokeBorder(.black.opacity(0.5), lineWidth: 1))
		    if thumb {
		      Circle().fill(
		        LinearGradient(
		          colors: [.gray, .white, .gray],
		          startPoint: .topLeading, endPoint: .bottomTrailing)
		      )
		      .overlay(Circle().strokeBorder(.white, lineWidth: 1.3))
		      .frame(width: 22, height: 22).shadow(radius: 2, y: 1)
		      .offset(x: fill - 11)
		    }
		  }
		  .frame(width: width, height: bounds.size.height, alignment: .leading)
		}
		.frame(height: 24)
	}
}
struct NanoSkipGlyph: Shape {
	func path(in box: CGRect) -> Path
	{
		var path = Path()
		let w = box.width
		let h = box.height
		for left in [0.0, 0.41] {
			path.move(to: CGPoint(x: left * w, y: 0))
			path.addLine(
				to: CGPoint(x: (left + 0.42) * w, y: h / 2))
			path.addLine(to: CGPoint(x: left * w, y: h))
			path.closeSubpath()
		}
		path.addRect(
			CGRect(x: w * 0.84, y: 0, width: w * 0.16, height: h))
		return path
	}
}
