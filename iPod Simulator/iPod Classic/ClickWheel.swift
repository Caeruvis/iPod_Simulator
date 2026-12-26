import SwiftUI

struct ClickWheel: View {
	@EnvironmentObject private var settings: AppPreferences
	@EnvironmentObject private var menu: MenuCase
	@GestureState private var pressing = false
	@State private var rotation = WheelRotation()
	@State private var start: Date?
	@State private var centerDown = false
	@State private var dragged = false
	@State private var cancelled = false
	let send: (WheelInput) -> Void

	private let diameter: CGFloat = 230

	private var wheel: some View {
		ZStack {
			Circle()
				.frame(width: diameter, height: diameter)
				.foregroundColor(.white)
				.shadow(color: .gray, radius: 1)

			Circle()
				.fill(settings.finish.caseColor)
				.frame(width: 90, height: 90)
				.overlay { center_highlight }
				.animation(
					.easeInOut(duration: 0.15),
					value: pressing)

			// Keep all hits on the same drag surface, including drags starting on a glyph.
			transport_controls.allowsHitTesting(false)
		}
		.frame(width: diameter, height: diameter)
		.contentShape(Circle())
	}

	@ViewBuilder
	private var center_highlight: some View {
		if pressing && centerDown && !dragged && !cancelled {
			center_shadow(
				color: .white.opacity(0.5), offset: -2,
				colors: [.clear, .button])
			center_shadow(
				color: .black.opacity(0.2), offset: 2,
				colors: [.button, .clear])
		} else {
			Circle().fill(settings.finish.caseColor).frame(
				width: 90, height: 90)
		}
	}

	private func center_shadow(
		color: Color, offset: CGFloat, colors: [Color]
	) -> some View
	{
		Circle()
			.stroke(color, lineWidth: 4)
			.blur(radius: 4)
			.offset(x: offset, y: offset)
			.mask(
				Circle().fill(
					LinearGradient(
						gradient: Gradient(
							colors: colors),
						startPoint: .topLeading,
						endPoint: .bottomTrailing
					)
				)
			)
	}

	private var transport_controls: some View {
		VStack(spacing: 60) {
			Text("MENU")
				.foregroundStyle(.button)
				.font(.custom("MyriadPro-Regular", size: 15))
				.padding(10)
			HStack(spacing: 140) {
				transport_icon("backward.end.alt.fill")
				transport_icon("forward.end.alt.fill")
			}
			transport_icon("playpause.fill")
		}
	}

	private func transport_icon(_ name: String) -> some View
	{
		Image(systemName: name)
			.font(.system(size: 15))
			.foregroundStyle(.button)
			.padding(10)
	}

	private var control: some View {
		wheel
			.gesture(touch)
			.onChange(of: pressing) { _, down in
				if !down {
					reset()
				}
			}
			.accessibilityElement(children: .ignore)
			.accessibilityIdentifier("classic.wheel")
			.accessibilityLabel("点按式转盘")
			.accessibilityValue(
				"\(menu.title) · \(menu.selected_index + 1)"
			)
			.accessibilityAction { send(.center) }
	}

	var body: some View {
		control.accessibilityAdjustableAction { direction in
			switch direction {
			case .increment:
				send(.rotate(1))
			case .decrement:
				send(.rotate(-1))
			@unknown default:
				break
			}
		}
		.accessibilityActions {
			Button("MENU") { send(.menu) }
			Button("下一首") { send(.next) }
			Button("上一首") { send(.previous) }
			Button("播放或暂停") { send(.playPause) }
			Button("评分与详情") { send(.holdCenter) }
		}
	}

	private var touch: some Gesture {
		DragGesture(minimumDistance: 0)
			.updating($pressing) { _, state, _ in state = true }
			.onChanged { value in
				if start == nil {
					start = value.time
					centerDown =
						radius(value.startLocation)
						<= 45
					rotation.begin(
						location: value.startLocation,
						diameter: diameter)
				}
				guard !cancelled else {
					return
				}
				let distance = radius(value.location)
				if distance > diameter / 2 + 15
					|| (centerDown && distance > 53) {
					cancelled = true
					return
				}
				if hypot(
					value.translation.width,
					value.translation.height) > 10 {
					dragged = true
				}
				guard !centerDown && distance > 43 else {
					return
				}
				let step = rotation.update(
					location: value.location,
					diameter: diameter)
				if let delta = step.direction {
					dragged = true
					settings.impact()
					settings.click()
					send(.rotate(delta))
				}
			}
			.onEnded { value in
				defer {
					reset()
				}
				guard let start, !dragged, !cancelled,
					radius(value.location) <= diameter / 2
				else {
					return
				}
				settings.impact(.medium)
				if centerDown {
					send(
						value.time.timeIntervalSince(
							start) >= 0.5
							? .holdCenter : .center)
				} else {
					let x =
						value.startLocation.x - diameter
						/ 2
					let y =
						value.startLocation.y - diameter
						/ 2
					if abs(x) > abs(y) {
						send(x > 0 ? .next : .previous)
					} else {
						send(y < 0 ? .menu : .playPause)
					}
				}
			}
	}

	private func radius(_ point: CGPoint) -> CGFloat
	{
		hypot(point.x - diameter / 2, point.y - diameter / 2)
	}

	private func reset()
	{
		rotation.reset()
		start = nil
		dragged = false
		cancelled = false
		centerDown = false
	}
}
