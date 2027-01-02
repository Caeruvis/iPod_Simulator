import Foundation

/// Keep the departing menu's title, selection and playback controls together.
struct ClassicFrame: Equatable {
	let page: ClassicPage
	var layer: PlaybackLayer = .info

	var state: MenuState { page.state }
	var split: Bool {
		state == .root || state == .music || state == .shuffleSongs
	}
}

/// Offsets in the Classic's 288 × 216 LCD. The wheel can change the logical
/// page immediately. Only the display keeps a second frame during a slide.
struct ClassicSlide {
	let from: ClassicFrame
	var to: ClassicFrame
	let direction: ClassicNavigationDirection
	let start: TimeInterval
	let duration: TimeInterval
	var end: TimeInterval { start + duration }

	private let kind: Kind
	private enum Kind {
		case leftMenu, reveal, covers, full
	}

	init(
		from: ClassicFrame, to: ClassicFrame,
		direction: ClassicNavigationDirection,
		now: TimeInterval, reversing previous: ClassicSlide? = nil
	)
	{
		self.from = from
		self.to = to
		self.direction = direction
		// Durations are estimates. Both panes must use the same clock.
		if from.split && to.split {
			kind = .leftMenu
			duration = 0.16
		} else if from.split || to.split {
			if from.state == .coverflow || to.state == .coverflow {
				kind = .covers
				duration = 0.20
			} else {
				kind = .reveal
				duration = 0.26
			}
		} else {
			kind = .full
			duration = 0.24
		}
		if let previous, previous.from.state == to.state,
			previous.to.state == from.state {
			start =
				now - (1 - previous.progress(at: now))
				* duration
		} else {
			start = now
		}
	}

	func progress(at now: TimeInterval) -> Double
	{
		min(1, max(0, (now - start) / duration))
	}

	struct Position: Equatable {
		var left: CGFloat = 0
		var preview: CGFloat = 0
		var full: CGFloat = 0
		var coverInBackground = false
	}

	func position(of state: MenuState, at now: TimeInterval) -> Position
	{
		let p = CGFloat(progress(at: now))
		let travel =
			(direction == .forward ? 1.0 : -1.0)
			* (state == from.state ? -p : 1 - p)
		let reveal = from.split ? 1 - p : p
		switch kind {
		case .leftMenu:
			return Position(left: 144 * travel)
		case .reveal:
			// The menu stops at the middle. The list continues over the stationary artwork.
			let edge = 288 * reveal
			return Position(left: min(0, edge - 144), full: edge)
		case .covers:
			let distance = 144 * (1 - reveal)
			return Position(
				left: -distance, preview: distance,
				coverInBackground: true)
		case .full:
			return Position(full: 288 * travel)
		}
	}
}

/// Scroll and flip have different durations. A new wheel event samples the
/// current pose so a quick MENU can reverse before the back ever appears.
struct ClassicCoverMotion {
	private struct Travel {
		let from: Double
		let to: Double
		let start: TimeInterval
		let duration: TimeInterval

		var end: TimeInterval { start + duration }

		func value(at time: TimeInterval) -> Double
		{
			guard duration > 0, time < end else {
				return to
			}
			let t = max(0, (time - start) / duration)
			return from + (to - from) * t * t * (3 - 2 * t)
		}
	}

	private let browse: Travel
	private let flip: Travel
	let turningAlbum: Int
	let closingRow: Int
	var end: TimeInterval { max(browse.end, flip.end) }

	init(
		from old: ClassicPage, to new: ClassicPage, now: TimeInterval,
		previous: ClassicCoverMotion?
	)
	{
		let position = previous?.position(at: now) ?? Double(old.cursor)
		let opening =
			previous?.opening(at: now) ?? (old.albumOpen ? 1 : 0)
		let target = new.albumOpen ? 1.0 : 0.0
		// When the wheel moves while a card closes, keep the back on the
		// original card until its front is visible again.
		turningAlbum =
			new.albumOpen
			? new.cursor : (previous?.turningAlbum ?? old.cursor)
		closingRow =
			old.albumOpen
			? old.albumRow : (previous?.closingRow ?? old.albumRow)
		if old.cursor == new.cursor, let previous {
			browse = previous.browse
		} else {
			browse = Travel(
				from: position, to: Double(new.cursor),
				start: now,
				duration: old.cursor == new.cursor ? 0 : 0.26)
		}
		if old.albumOpen == new.albumOpen, let previous {
			flip = previous.flip
		} else {
			flip = Travel(
				from: opening, to: target, start: now,
				duration: 0.48 * abs(target - opening))
		}
	}

	func position(at time: TimeInterval) -> Double
	{
		browse.value(at: time)
	}
	func opening(at time: TimeInterval) -> Double
	{
		flip.value(at: time)
	}
}

/// Each displayed angle belongs to exactly one side of the album.
struct ClassicAlbumFace {
	let angle: Double
	var showsTracks: Bool { angle >= 90 }

	// The artwork is centered at y = 74 in the 192 pt pane. The track list
	// uses the whole pane, so move its center to y = 96 during the turn.
	var verticalOffset: Double {
		-22 * (1 - angle / 180)
	}

	func rotation(side: Double) -> Double
	{
		// Blend the side tilt into the front only. At the edge, both faces
		// must meet at exactly 90 degrees even if the wheel is still moving.
		if showsTracks {
			return angle - 180
		}
		return angle + side * (1 - angle / 90)
	}
}
