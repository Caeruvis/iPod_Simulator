import SwiftUI

struct NanoHome: View {
	@EnvironmentObject private var nano: NanoState
	@EnvironmentObject private var settings: AppPreferences

	var body: some View {
		VStack(spacing: 0) {
			TabView(selection: $nano.page) {
				ForEach(NanoState.pages.indices, id: \.self) {
					page in
					LazyVGrid(
						columns: [
							.init(.fixed(124)),
							.init(.fixed(124))
						], spacing: 8
					) {
						ForEach(NanoState.pages[page]) {
							app in
							shortcut(app)
						}
					}
					.frame(
						maxHeight: .infinity,
						alignment: .top
					)
					.padding(.top, 6)
					.tag(page)
				}
			}
			.tabViewStyle(.page(indexDisplayMode: .never))
			.accessibilityIdentifier("nano.pages")

			HStack(spacing: 9) {
				ForEach(NanoState.pages.indices, id: \.self) {
					page in
					Circle().fill(
						.white.opacity(
							page == nano.page
								? 1 : 0.46)
					)
					.frame(width: 7, height: 7)
				}
			}
			.shadow(color: .black.opacity(0.5), radius: 1, y: 1)
			.frame(height: 21)
			.accessibilityElement(children: .ignore)
			.accessibilityLabel(
				"第 \(nano.page + 1) 页，共 \(NanoState.pages.count) 页"
			)
			.accessibilityIdentifier("nano.page")
		}
	}

	private func shortcut(_ app: NanoApp) -> some View
	{
		Button {
			settings.impact()
			nano.open(.app(app))
		} label: {
			VStack(spacing: 4) {
				NanoIcon(app: app)
				Text(app.rawValue)
					.font(
						.system(
							size: 15,
							weight: .semibold)
					)
					.lineLimit(1)
					.shadow(
						color: .black.opacity(0.9),
						radius: 1.6, y: 1)
			}
			.frame(width: 118, height: 106)
			.contentShape(Rectangle())
		}
		.buttonStyle(.plain)
		.accessibilityLabel(app.rawValue)
		.accessibilityIdentifier("nano.app.\(String(describing: app))")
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
				Color(red: 0.31, green: 0.57, blue: 0.66),
				Color(red: 0.61, green: 0.70, blue: 0.73),
				Color(red: 0.43, green: 0.48, blue: 0.51)
			], startPoint: .top, endPoint: .bottom
		)
		.overlay {
			Canvas { context, _ in
				for (x, y, r) in Self.drops {
					let bubble = Path(
						ellipseIn: CGRect(
							x: x - r, y: y - r,
							width: 2 * r,
							height: 2 * r))
					let shade = Gradient(colors: [
						.white.opacity(0.60), .clear,
						.black.opacity(0.31)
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
							.black.opacity(0.18)),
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
							.white.opacity(0.82)))
				}
			}
		}
		.allowsHitTesting(false)
		.accessibilityHidden(true)
	}
}
