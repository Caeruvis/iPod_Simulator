import SwiftUI

struct NanoShell<Display: View>: View {
	@EnvironmentObject private var settings: AppPreferences
	let display: Display
	let action: (NanoGeometry.Key) -> Void

	private typealias Layout = NanoGeometry

	var body: some View {
		ZStack(alignment: .topLeading) {
			ForEach(Layout.Key.allCases, id: \.self) { key in
				control(key)
			}

			RoundedRectangle(
				cornerSize: Layout.corner, style: .circular
			)
			.fill(settings.finish.caseSurface)
			.frame(
				width: Layout.body.width,
				height: Layout.body.height
			)
			.shadow(radius: 5)
			.allowsHitTesting(false)

			glass
				.frame(
					width: Layout.glass.width,
					height: Layout.glass.height
				)
				.offset(
					x: Layout.glass.minX,
					y: Layout.glass.minY
				)
				.allowsHitTesting(false)

			display
				.frame(
					width: NanoInterface.canvas,
					height: NanoInterface.canvas
				)
				.clipped()
				.scaleEffect(
					Layout.screenSide / NanoInterface.canvas
				)
				.frame(
					width: Layout.screenSide,
					height: Layout.screenSide
				)
				.offset(
					x: Layout.screenCenter.x - Layout
						.screenSide / 2,
					y: Layout.screenCenter.y - Layout
						.screenSide / 2)
		}
		.frame(width: Layout.body.width, height: Layout.body.height)
		.frame(width: Layout.size.width, height: Layout.size.height)
		.accessibilityElement(children: .contain)
		.accessibilityIdentifier("nano.device")
	}

	private var glass: some View {
		let shape = RoundedRectangle(
			cornerRadius: Layout.glassRadius, style: .circular)
		return shape.fill(
			LinearGradient(
				stops: [
					.init(
						color: Color(white: 0.09),
						location: 0),
					.init(
						color: Color(white: 0.19),
						location: 0.23),
					.init(
						color: Color(white: 0.075),
						location: 0.70),
					.init(
						color: Color(white: 0.055),
						location: 1)
				], startPoint: .top, endPoint: .bottom)
		)
		.overlay(
			shape.strokeBorder(.black.opacity(0.6), lineWidth: 0.6))
	}

	private func control(_ key: Layout.Key) -> some View
	{
		let label: String
		switch key {
		case .minus:
			label = "减小音量"
		case .plus:
			label = "增大音量"
		case .home:
			label = "回到主屏幕"
		}
		return Button {
			settings.impact()
			action(key)
		} label: {
			Image(
				systemName: key == .home
					? "house.fill" : key.rawValue)
		}
		.buttonStyle(TopKeyStyle(key: key, finish: settings.finish))
		.accessibilityLabel(label)
		.accessibilityIdentifier("nano.\(key.rawValue)")
		.offset(x: key.target.minX, y: key.target.minY)
	}
}

private struct TopKeyStyle: ButtonStyle {
	let key: NanoGeometry.Key
	let finish: ShellFinish
	@Environment(\.accessibilityReduceMotion) private var reduceMotion

	func makeBody(configuration: Configuration) -> some View
	{
		configuration.label
			.font(.system(size: 13, weight: .semibold))
			.foregroundStyle(.primary)
			.frame(
				width: key == .home ? key.cap.width : 28,
				height: 28
			)
			.background(
				Color(
					configuration.isPressed
						? UIColor.systemGray3
						: .systemGray5), in: Capsule()
			)
			.offset(y: -5)
			.frame(
				width: key.target.width,
				height: key.target.height
			)
			.overlay(alignment: .bottom) {
				// Only the shallow crown protrudes above the case.
				RoundedRectangle(
					cornerSize: CGSize(
						width: NanoGeometry.Key.minus
							.cap.width / 2,
						height: key.cap.height / 2),
					style: .circular
				)
				.fill(finish.keySurface)
				.frame(
					width: key.cap.width,
					height: key.cap.height * 1.5
				)
				.offset(
					y: key.cap.height
						* (configuration.isPressed
							? 1.35 : 0.5))
			}
			.contentShape(Rectangle())
			.animation(
				reduceMotion ? nil : .easeOut(duration: 0.09),
				value: configuration.isPressed)
	}
}
