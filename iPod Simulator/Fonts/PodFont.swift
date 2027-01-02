import SwiftUI
import UIKit

/// The bundled Myriad Pro face has no Chinese glyphs. Give mixed-language
/// labels a Heiti fallback and leave other scripts to system font matching.
enum PodFont {
	private static let regular = descriptor(
		"STHeitiSC-Light", fallback: "PingFangSC-Regular")
	private static let emphasis = descriptor(
		"STHeitiSC-Medium", fallback: "PingFangSC-Medium")

	private static func descriptor(_ heiti: String, fallback: String)
		-> UIFontDescriptor
	{
		// Some iOS versions alias Heiti Light to a thinner PingFang Light.
		let chinese =
			UIFont(name: heiti, size: 15)?.fontName == heiti
			? heiti : fallback
		return UIFontDescriptor(name: "MyriadPro-Regular", size: 0)
			.addingAttributes([
				.cascadeList: [
					UIFontDescriptor(
						name: chinese, size: 0)
				]
			])
	}

	static func face(_ size: CGFloat, weight: Font.Weight = .regular)
		-> UIFont
	{
		let strong =
			weight == .medium || weight == .semibold
			|| weight == .bold
		return UIFont(
			descriptor: strong ? emphasis : regular, size: size)
	}

	// UIKit draws the Shuffle switch and the library's inline title itself.
	@MainActor static func configureControls()
	{
		let segmented = UISegmentedControl.appearance()
		for state: UIControl.State in [.normal, .selected] {
			segmented.setTitleTextAttributes(
				[.font: face(13)], for: state)
		}
		let headline = UIFont.preferredFont(forTextStyle: .headline)
		UINavigationBar.appearance().titleTextAttributes = [
			.font: face(headline.pointSize, weight: .semibold)
		]
	}
}

extension Font {
	/// Point sizes inside a simulated LCD scale with the device shell.
	static func iPod(_ size: CGFloat, weight: Weight = .regular) -> Font
	{
		Font(PodFont.face(size, weight: weight)).weight(weight)
	}
}

extension View {
	/// App controls outside the LCD follow the user's Dynamic Type size.
	func iPodTextStyle(_ style: UIFont.TextStyle) -> some View
	{
		modifier(PodTextStyle(style: style))
	}
}

private struct PodTextStyle: ViewModifier {
	@Environment(\.dynamicTypeSize) private var dynamicTypeSize
	let style: UIFont.TextStyle

	func body(content: Content) -> some View
	{
		let traits = UITraitCollection(
			preferredContentSizeCategory: UIContentSizeCategory(
				dynamicTypeSize))
		let size = UIFont.preferredFont(
			forTextStyle: style, compatibleWith: traits
		).pointSize
		return content.font(
			.iPod(
				size,
				weight: style == .headline
					? .semibold : .regular))
	}
}
