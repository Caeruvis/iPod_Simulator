import SwiftUI

struct iPodShuffle: View {
	@EnvironmentObject private var vm: MusicPlayerViewModel
	@EnvironmentObject private var controller: ShuffleController
	@EnvironmentObject private var settings: AppPreferences
	@Environment(\.scenePhase) private var phase

	var body: some View {
		VStack(spacing: 0) {
			HStack(spacing: 8) {
				Spacer()
				key(.voice, "waveform", size: 38)
					.background(
						Color(
							UIColor
								.secondarySystemFill
						), in: Circle())
				Picker(
					"播放模式",
					selection: Binding(
						get: { controller.mode },
						set: { controller.switchTo($0) }
					)
				) {
					Image(systemName: "shuffle")
						.accessibilityLabel("随机播放").tag(
							ShuffleSwitch.shuffle)
					Image(systemName: "repeat")
						.accessibilityLabel("重复播放").tag(
							ShuffleSwitch.repeatAll)
					Text("OFF").tag(ShuffleSwitch.off)
				}
				.pickerStyle(.segmented)
				.frame(width: 144)
				.accessibilityIdentifier("shuffle.mode")
			}
			.padding(.bottom, 8)
			HStack(spacing: 0) {
				Spacer()
				topSwitch.offset(
					y: controller.pressed == .voice ? 3 : 0)
				topSwitch.offset(
					x: 34 + CGFloat(
						controller.mode.rawValue) * 43
				)
				.animation(
					.easeInOut(duration: 0.2),
					value: controller.mode)
			}.padding(.trailing, 120)
			ZStack {
				caseSurface
				Circle().strokeBorder(.black, lineWidth: 60)
					.frame(width: 260, height: 260)
					.overlay {
						Circle().stroke(
							.white.opacity(0.32),
							lineWidth: 8
						)
						.frame(width: 204, height: 204)
						.blur(radius: 10)
					}
				key(.plus, "plus", size: 60).offset(y: -101)
				key(
					.previous, "backward.end.alt.fill",
					size: 60
				).offset(x: -101)
				key(.next, "forward.end.alt.fill", size: 60)
					.offset(x: 101)
				key(.minus, "minus", size: 60).offset(y: 101)
				key(
					.center,
					controller.locked
						? "lock.fill"
						: "playpause.fill", size: 140
				)
				.background(
					settings.finish.color.gradient,
					in: Circle())
			}
			.frame(width: 327, height: 300)
			status.frame(height: 61)
		}
		.frame(width: 327, height: 420)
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

	private var caseSurface: some View {
		let metal = settings.finish.color
		return RoundedRectangle(cornerRadius: 5)
			.fill(
				LinearGradient(
					colors: [metal, metal, metal],
					startPoint: .leading,
					endPoint: .trailing)
			)
			.overlay {
				RoundedRectangle(cornerRadius: 5)
					.fill(
						LinearGradient(
							stops: [
								.init(
									color:
										.black
										.opacity(
											0.4
										),
									location:
										0
								),
								.init(
									color:
										.white
										.opacity(
											0.2
										),
									location:
										0.07
								),
								.init(
									color:
										.clear,
									location:
										0.16
								),
								.init(
									color:
										.clear,
									location:
										0.86
								),
								.init(
									color:
										.white
										.opacity(
											0.19
										),
									location:
										0.94
								),
								.init(
									color:
										.black
										.opacity(
											0.36
										),
									location:
										1
								)
							], startPoint: .leading,
							endPoint: .trailing))
			}
			.shadow(color: .black.opacity(0.25), radius: 8, y: 5)
	}

	private var topSwitch: some View {
		RoundedRectangle(cornerRadius: 1)
			.fill(
				LinearGradient(
					colors: [.gray, .white, .gray],
					startPoint: .leading,
					endPoint: .trailing)
			)
			.frame(width: 25, height: 5)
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
					size: key == .voice ? 17 : 24,
					weight: .bold)
			)
			.foregroundStyle(ink)
			.opacity(controller.pressed == key ? 0.42 : 1)
			.frame(width: size, height: size)
			.contentShape(Circle())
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
