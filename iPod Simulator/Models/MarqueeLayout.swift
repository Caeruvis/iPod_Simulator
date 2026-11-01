import Foundation

/// A frame's timing and fade values, independent of the view hierarchy.
struct MarqueeLayout {
	let needs_scrolling: Bool
	let is_scrolling: Bool
	let offset: CGFloat
	let fade_fraction: CGFloat

	init(
		text: String, text_width: CGFloat, character_width: CGFloat,
		container_width: CGFloat, time: TimeInterval, speed: CGFloat,
		delay: TimeInterval, character_limit: Int
	)
	{
		needs_scrolling =
			text.contains_cjk
			? text.count > 7 : text.utf16.count > character_limit
		let scroll_duration = (text_width + 30) / speed
		let cycle_duration = scroll_duration + delay
		let position =
			cycle_duration > 0
			? time.truncatingRemainder(dividingBy: cycle_duration)
			: 0
		is_scrolling = position < scroll_duration
		offset =
			is_scrolling && needs_scrolling
			? -CGFloat(position) * speed : 0
		fade_fraction =
			container_width > 0
			? character_width * 3 / container_width : 0
	}
}

extension String {
	var contains_cjk: Bool {
		unicodeScalars.contains { scalar in
			switch scalar.value {
			case 0x4E00 ... 0x9FFF, 0x3400 ... 0x4DBF,
				0xF900 ... 0xFAFF,
				0x3040 ... 0x309F, 0x30A0 ... 0x30FF:
				return true
			default:
				return false
			}
		}
	}
}
