import SwiftUI

struct NanoHome: View {
	@EnvironmentObject private var nano: NanoState
	@EnvironmentObject private var settings: AppPreferences
	@Environment(\.nanoDrag) private var slide
	@Environment(\.accessibilityReduceMotion) private var reduceMotion
	@GestureState private var placement: (app: NanoApp, point: CGPoint)?

	private var small: Bool { nano.smallIcons }
	private var width: CGFloat { small ? 92 : 152 }

	var body: some View {
		ZStack {
			ForEach(nano.icons) { app in
				if let index = nano.icons.firstIndex(of: app) {
					shortcut(app, index)
				}
			}
			if small {
				NanoDots(
					count: nano.pageCount,
					selected: nano.page, home: true
				)
				.position(x: 144, y: 278)
				.allowsHitTesting(false)
			}
		}
		.frame(width: 288, height: 288)
		.coordinateSpace(name: "nano.homeScreen")
		.clipped()
		.contentShape(Rectangle())
		.accessibilityElement(children: .contain)
		.accessibilityIdentifier("nano.pages")
		.accessibilityScrollAction { edge in
			let step = edge == .trailing ? 1 : -1
			nano.selectPanel(
				nano.page + step, photoCount: 0, lyrics: false)
		}
	}

	private func center(_ index: Int) -> CGPoint
	{
		let relative =
			CGFloat(index / nano.perPage - nano.page)
			* nano.pageWidth
		let x: CGFloat =
			small ? (index.isMultiple(of: 2) ? 75 : 213) : 144
		let y: CGFloat = small ? (index % 4 < 2 ? 80 : 204) : 137
		return CGPoint(x: x + relative + slide, y: y)
	}

	private func shortcut(_ app: NanoApp, _ index: Int) -> some View
	{
		let selected = index / nano.perPage == nano.page
		let moving = placement?.app == app
		let point = (moving ? placement?.point : nil) ?? center(index)
		let wiggle = nano.editing && !reduceMotion && !moving
		return TimelineView(
			.animation(minimumInterval: 1 / 30, paused: !wiggle)
		) { tick in
			let time = tick.date.timeIntervalSinceReferenceDate
			NanoIcon(app: app)
				.scaleEffect(width / 80)
				.frame(width: width, height: width)
				.rotationEffect(
					.degrees(
						wiggle
							? 2.4
								* sin(
									time
										* 34
										+ Double(
											index
										)
								) : 0))
		}
		.overlay(alignment: .bottom) {
			Text(app.rawValue)
				.font(
					.system(
						size: small ? 17 : 25,
						weight: .bold)
				)
				.foregroundStyle(.white)
				.lineLimit(1).minimumScaleFactor(0.7)
				.frame(
					width: small ? 135 : 203,
					height: small ? 24 : 34
				)
				.shadow(
					color: .black.opacity(0.92),
					radius: 1.3, y: 1.6
				)
				.offset(y: small ? 25 : 46)
				.opacity(small || selected ? 1 : 0)
		}
		.scaleEffect(moving ? 1.08 : 1)
		.opacity(moving ? 0.82 : 1)
		.frame(width: small ? 133 : 205, height: small ? 121 : 227)
		.contentShape(Rectangle())
		.gesture(holdOrOpen(app, index))
		.gesture(reorder(app), isEnabled: nano.editing)
		.accessibilityElement(children: .ignore)
		.accessibilityAddTraits(.isButton)
		.accessibilityLabel(app.rawValue)
		.accessibilityIdentifier(
			"nano.app.\(String(describing: app))",
			isEnabled: selected && nano.current == nil
		)
		.accessibilityAction { open(app, index) }
		.accessibilityHidden(true, isEnabled: !selected)
		.position(point)
		.zIndex(moving ? 1 : 0)
	}

	private func holdOrOpen(_ app: NanoApp, _ index: Int) -> some Gesture
	{
		LongPressGesture(minimumDuration: 0.62, maximumDistance: 11)
			.exclusively(before: TapGesture())
			.onEnded { result in
				switch result {
				case .first:
					settings.impact()
					nano.toggleEditing()
				case .second:
					open(app, index)
				}
			}
	}

	private func open(_ app: NanoApp, _ index: Int)
	{
		guard !nano.editing else {
			return
		}
		if index / nano.perPage != nano.page {
			withAnimation(
				reduceMotion ? nil : .easeOut(duration: 0.2)
			) {
				nano.page = index / nano.perPage
			}
			return
		}
		settings.impact()
		nano.open(.app(app))
	}

	private func reorder(_ app: NanoApp) -> some Gesture
	{
		DragGesture(
			minimumDistance: 6,
			coordinateSpace: .named("nano.homeScreen")
		)
		.updating($placement) { event, value, _ in
			value = (app, event.location)
		}
		.onEnded { event in
			let p = event.location
			let margin: CGFloat = small ? 20 : 91
			let delta =
				p.x < margin ? -1 : (p.x > 288 - margin ? 1 : 0)
			let page = min(
				nano.pageCount - 1, max(0, nano.page + delta))
			let cell = (p.y > 146 ? 2 : 0) + (p.x > 144 ? 1 : 0)
			withAnimation(
				reduceMotion ? nil : .easeOut(duration: 0.19)
			) {
				nano.moveIcon(
					app,
					to: page * nano.perPage
						+ (small ? cell : 0))
			}
		}
	}
}

/// Fixed droplets in screen coordinates, so the wallpaper stays put while the icons move.
struct NanoWallpaper: View {
	private static let drops: [(CGFloat, CGFloat, CGFloat)] = [
		(4, 12, 3), (14, 31, 9), (26, 2, 4), (41, 21, 3), (57, 6, 6),
		(72, 23, 2), (81, 15, 8), (108, 37, 5), (113, 1, 3),
		(157, 2, 5),
		(173, 32, 3), (189, 9, 5), (207, 31, 11), (227, 21, 2),
		(270, 0, 7),
		(280, 36, 4), (261, 54, 8), (283, 66, 3), (14, 69, 4),
		(26, 54, 2),
		(5, 102, 7), (28, 96, 3), (63, 66, 12), (97, 115, 6),
		(119, 66, 3),
		(145, 53, 6), (128, 91, 4), (149, 81, 2), (157, 107, 8),
		(259, 87, 4),
		(246, 96, 2), (283, 104, 7), (272, 127, 3), (10, 133, 4),
		(135, 133, 3),
		(30, 159, 6), (4, 196, 4), (121, 169, 8), (136, 161, 3),
		(150, 201, 5),
		(276, 180, 9), (261, 195, 3), (193, 213, 9), (235, 136, 4),
		(101, 182, 3),
		(23, 233, 4), (4, 259, 9), (46, 279, 5), (132, 239, 4),
		(267, 267, 5), (256, 272, 2), (127, 211, 2), (124, 113, 2),
		(13, 236, 2), (135, 50, 2), (38, 10, 2), (210, 48, 2),
		(275, 25, 2),
		(79, 29, 2), (22, 87, 2), (9, 51, 2), (221, 27, 2),
		(244, 11, 2),
		(172, 21, 1.5), (39, 143, 2), (138, 77, 1.5), (255, 66, 1.5)
	]

	var body: some View {
		LinearGradient(
			colors: [
				Color(red: 0.30, green: 0.59, blue: 0.66),
				Color(red: 0.59, green: 0.71, blue: 0.74),
				Color(red: 0.73, green: 0.75, blue: 0.76),
				Color(red: 0.71, green: 0.73, blue: 0.75),
				Color(red: 0.69, green: 0.71, blue: 0.72)
			], startPoint: .top, endPoint: .bottom
		)
		.overlay {
			Canvas { context, _ in
				// Fine condensation is concentrated along the blue top of the glass.
				for i in 0 ..< 160 {
					let x = CGFloat(
						(i * 71 + i * i * 5) % 293)
					let y = CGFloat(
						(i * 137 + i * i * 3) % 269)
					let point = CGRect(
						x: x, y: y * y / 270,
						width: 1.6, height: 1.8)
					context.fill(
						Path(ellipseIn: point),
						with: .color(
							.black.opacity(0.36)))
					context.fill(
						Path(
							ellipseIn:
								point.offsetBy(
									dx:
										0.35,
									dy: 1)),
						with: .color(
							.white.opacity(0.74)))
				}
				for (x, y, r) in Self.drops {
					let bubble = Path(
						ellipseIn: CGRect(
							x: x - r, y: y - r,
							width: 2 * r,
							height: 2 * r))
					let shade = Gradient(colors: [
						.white.opacity(0.96), .clear,
						.black.opacity(0.53)
					])
					context.fill(
						bubble,
						with: .radialGradient(
							shade,
							center: CGPoint(
								x: x + 0.2 * r,
								y: y + 0.68 * r),
							startRadius: 0,
							endRadius: 1.65 * r))
					context.stroke(
						bubble,
						with: .color(
							.black.opacity(0.28)),
						lineWidth: 0.55)
					let glint = CGRect(
						x: x - 0.56 * r,
						y: y - 0.69 * r,
						width: 0.37 * r,
						height: 0.25 * r
					)
					context.fill(
						Path(ellipseIn: glint),
						with: .color(
							.white.opacity(0.91)))
				}
			}
		}
		.allowsHitTesting(false)
		.accessibilityHidden(true)
	}
}
