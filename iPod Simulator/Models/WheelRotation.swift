import Foundation

/// Keeps the original click-wheel direction and threshold rules in one place.
struct WheelRotation {
	private(set) var last_angle: CGFloat = 0
	private(set) var counter: CGFloat = 0

	struct Step {
		let haptic: Bool
		let direction: Int?
	}

	mutating func begin(location: CGPoint, diameter: CGFloat)
	{
		_ = update(location: location, diameter: diameter)
		reset()
	}

	mutating func update(location: CGPoint, diameter: CGFloat) -> Step
	{
		var angle =
			atan2(
				location.x - diameter / 2,
				diameter / 2 - location.y) * 180 / .pi
		if angle < 0 {
			angle += 360
		}
		var delta = last_angle - angle
		if delta > 180 {
			delta -= 360
		}
		if delta < -180 {
			delta += 360
		}
		last_angle = angle
		if abs(delta) < 20 {
			counter += delta
		}
		let haptic = counter > 15 || counter < -15
		let direction: Int? =
			counter > 20 ? -1 : (counter < -20 ? 1 : nil)
		if direction != nil {
			counter = 0
		}
		return Step(haptic: haptic, direction: direction)
	}

	mutating func reset()
	{
		counter = 0
	}
}
