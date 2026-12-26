import SwiftUI

struct iPodShuffle: View {
	@EnvironmentObject private var vm: MusicPlayerViewModel
	@EnvironmentObject private var controller: ShuffleController
	@EnvironmentObject private var settings: AppPreferences
	@Environment(\.scenePhase) private var phase

	static let size = CGSize(width: 375, height: 375)

	var body: some View {
		ZStack {
			mode_controls
			device_shell
		}
		.overlay(alignment: .bottom) {
			// Transient feedback never moves the shell or the physical switches.
			status.frame(width: 300, height: 52).offset(y: 23)
		}
		.onAppear { controller.attach(vm, settings: settings) }
		.onDisappear { controller.detach() }
		.onChange(of: phase) { _, value in
			if value != .active {
				controller.clearTransient()
			}
		}
		.onChange(of: vm.libraryRevision) { _, _ in
			controller.clearTransient()
		}
		.onChange(of: vm.playback_mode) { _, _ in controller.syncMode()
		}
		.onChange(of: vm.is_playing) { _, _ in controller.syncMode() }
	}

	@ViewBuilder private var status: some View {
		if let selection = controller.candidate {
			VStack(spacing: 3) {
				Label(
					selection.name,
					systemImage: "music.note.list"
				).lineLimit(1).font(.headline)
				Text("语音键或下一首切换 · 中央键确认").font(.caption)
					.foregroundStyle(.secondary)
			}.accessibilityElement(children: .combine)
				.accessibilityIdentifier("shuffle.selection")
				.accessibilityValue(selection.name)
		} else if let error = vm.playbackError {
			Text(error).font(.caption).lineLimit(2).foregroundStyle(
				.red)
		} else if controller.mode != .off {
			if vm.source == .appleMusic {
				SystemMusicVolume().frame(width: 235)
			} else if controller.displayingVolume {
				HStack {
					Image(systemName: "speaker.wave.2.fill")
					ProgressView(value: vm.current_volume)
					Text(
						"\(Int((vm.current_volume * 100).rounded()))%"
					).monospacedDigit()
				}.font(.footnote).frame(width: 205)
					.accessibilityElement(
						children: .combine
					).accessibilityIdentifier(
						"shuffle.volume")
			} else if vm.songs.isEmpty {
				Text(vm.libraryState.message).font(.footnote)
					.foregroundStyle(.secondary)
			}
		}
	}

	private var mode_controls: some View {
		HStack(spacing: 0) {
			key(.voice, "message", size: 28)
			Picker(
				"",
				selection: Binding(
					get: { controller.mode },
					set: { controller.switchTo($0) }
				)
			) {
				Image(systemName: "shuffle")
					.accessibilityLabel("随机播放")
					.tag(ShuffleSwitch.shuffle).font(
						.system(size: 10))
				Image(systemName: "repeat")
					.accessibilityLabel("重复播放")
					.tag(ShuffleSwitch.repeatAll).font(
						.system(size: 10))
				Text("OFF").tag(ShuffleSwitch.off).font(
					.custom("MyriadPro-Regular", size: 10))
			}
			.frame(width: 100, height: 28)
			.pickerStyle(.segmented)
			.padding()
			.accessibilityIdentifier("shuffle.mode")
		}
		.offset(x: 100, y: -187.5)
	}

	private var device_shell: some View {
		VStack(spacing: 0) {
			top_switches
			ZStack {
				case_surface
				wheel_surface
				Circle().foregroundStyle(
					settings.finish.caseColor
				)
				.frame(width: 160, height: 160)
				key(.plus, "plus", size: 60).offset(y: -105)
				key(
					.previous, "backward.end.alt.fill",
					size: 60
				).offset(x: -105)
				key(
					.center,
					controller.locked
						? "lock.fill"
						: "playpause.fill", size: 140)
				key(.next, "forward.end.alt.fill", size: 60)
					.offset(x: 105)
				key(.minus, "minus", size: 60).offset(y: 105)
			}
		}
		.frame(width: Self.size.width, height: Self.size.height)
	}

	private var top_switches: some View {
		HStack(spacing: 0) {
			switch_surface
				.offset(y: controller.pressed == .voice ? 3 : 0)
				.animation(
					.easeInOut(duration: 0.1),
					value: controller.pressed == .voice
				)
				.offset(x: 50)
			switch_surface
				.offset(
					x: 90 + CGFloat(
						controller.mode.rawValue) * 20
				)
				.animation(
					.easeInOut(duration: 0.2),
					value: controller.mode)
		}
	}

	private var switch_surface: some View {
		Rectangle()
			.fill(
				LinearGradient(
					gradient: Gradient(stops: [
						.init(
							color: settings.finish
								.caseColor,
							location: 0),
						.init(
							color: .white,
							location: 0.48),
						.init(
							color: .white,
							location: 0.52),
						.init(
							color: settings.finish
								.caseColor,
							location: 1)
					]), startPoint: .leading,
					endPoint: .trailing
				)
			)
			.frame(width: 25, height: 5)
	}

	private var case_surface: some View {
		Rectangle()
			.fill(
				LinearGradient(
					gradient: Gradient(stops: [
						.init(
							color: .gray,
							location: 0),
						.init(
							color: settings.finish
								.caseColor,
							location: 0.08),
						.init(
							color: settings.finish
								.caseColor,
							location: 0.92),
						.init(
							color: .gray,
							location: 1)
					]), startPoint: .leading,
					endPoint: .trailing
				)
			)
			.frame(width: 327, height: 300)
			.shadow(radius: 5, x: 0, y: 0)
	}

	private var wheel_surface: some View {
		ZStack {
			Circle().stroke(Color.black, lineWidth: 60)
			wheel_highlight(from: .topLeading, to: .bottomTrailing)
			wheel_highlight(from: .bottomTrailing, to: .topLeading)
		}
		.frame(width: 200, height: 200)
	}

	private func wheel_highlight(from start: UnitPoint, to end: UnitPoint)
		-> some View
	{
		Circle()
			.stroke(
				LinearGradient(
					gradient: Gradient(colors: [
						.white.opacity(0.5),
						.gray.opacity(0)
					]),
					startPoint: start, endPoint: end
				), lineWidth: 10
			)
			.blur(radius: 10)
	}

	private func key(_ key: ShuffleKey, _ icon: String, size: CGFloat)
		-> some View
	{
		ShuffleButton(key: key, icon: icon, size: size)
	}
}

private struct ShuffleButton: View {
	@EnvironmentObject private var controller: ShuffleController
	@EnvironmentObject private var settings: AppPreferences
	@GestureState private var tracking = false
	@State private var began = false
	let key: ShuffleKey
	let icon: String
	let size: CGFloat

	private var ink: Color {
		if key == .voice {
			return .primary
		}
		if key == .center && settings.finish == .silver {
			return .black
		}
		return .white
	}

	var body: some View {
		Image(systemName: icon)
			.font(
				.system(
					size: key == .voice ? 12 : 24,
					weight: key == .plus || key == .minus
						? .bold : .regular)
			)
			.foregroundStyle(ink)
			.frame(width: size, height: size)
			.background {
				if key == .voice {
					Circle().fill(
						Color(UIColor.systemGray5))
				}
			}
			.contentShape(
				Circle().inset(by: key == .voice ? -8 : 0)
			)
			.gesture(
				DragGesture(minimumDistance: 0)
					.updating($tracking) { _, state, _ in
						state = true
					}
					.onChanged { value in
						if !began {
							began = true
							controller.down(key)
						}
						if !inside(value.location) {
							controller.cancelPress(
								key)
						}
					}
					.onEnded { value in
						if inside(value.location) {
							controller.up(key)
						} else {
							controller.cancelPress(
								key)
						}
						began = false
					}
			)
			.onChange(of: tracking) { _, active in
				if !active && began {
					controller.cancelPress(key)
					began = false
				}
			}
			.onDisappear { controller.cancelPress(key) }
			.accessibilityElement(children: .ignore)
			.accessibilityLabel(
				key == .center && controller.locked
					? "已锁定" : key.rawValue
			)
			.accessibilityIdentifier(
				"shuffle.\(String(describing: key))"
			)
			.accessibilityAddTraits(.isButton)
			.accessibilityAction {
				controller.down(key)
				controller.up(key)
			}
	}

	private func inside(_ point: CGPoint) -> Bool
	{
		hypot(point.x - size / 2, point.y - size / 2) <= size / 2 + 8
	}
}
