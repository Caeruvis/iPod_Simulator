import Foundation

/// Front elevation from page 5 of Apple's sixth-generation iPod nano guide.
/// All measurements start at the top left of the metal case, excluding the keys.
/// Use the same 327-point body width as Shuffle, then scale the whole device to fit.
enum NanoGeometry {
	private static let scale: CGFloat = 327 / 106.358
	static let body = CGSize(width: 327, height: 97.701 * scale)
	static let corner = CGSize(width: 2.465 * scale, height: 0.302 * scale)
	static let glass = CGRect(
		x: 5.624 * scale, y: 1.242 * scale,
		width: 95.104 * scale, height: 94.705 * scale)
	static let glassRadius = 9.26 * scale

	// The printed screen aperture is 75.817 × 75.597. Keep the LCD exactly square.
	static let screenSide = (75.817 + 75.597) / 2 * scale
	static let screenCenter = CGPoint(x: body.width / 2, y: 48.787 * scale)
	static let controlHeight: CGFloat = 60
	static let size = CGSize(
		width: 375, height: body.height + 2 * controlHeight)

	enum Key: String, CaseIterable {
		case minus, plus, home

		var cap: CGRect {
			let left: CGFloat
			switch self {
			case .minus:
				left = 2.307
			case .plus:
				left = 25.515
			case .home:
				left = 81.242
			}
			let height = 0.972 * scale
			return CGRect(
				x: left * scale, y: -height,
				width: (self == .home ? 22.868 : 9.438) * scale,
				height: height)
		}

		// The drawing shows only the edge of each key. Its control above
		// the case has its own larger target and stays aligned with the cap.
		var target: CGRect {
			let width = max(52, cap.width + 8)
			return CGRect(
				x: cap.midX - width / 2, y: -controlHeight,
				width: width, height: controlHeight)
		}
	}
}
