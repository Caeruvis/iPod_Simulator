import Combine
import UIKit

enum ShuffleSwitch: Int, CaseIterable {
	case shuffle, repeatAll, off
}

enum ShuffleKey: String {
	case voice = "VoiceOver"
	case plus = "增大音量"
	case minus = "减小音量"
	case previous = "上一首"
	case next = "下一首"
	case center = "播放或暂停"

	var holdTime: Duration {
		switch self {
		case .center:
			.seconds(2)
		case .voice:
			.milliseconds(500)
		default:
			.milliseconds(450)
		}
	}
}

@MainActor
final class ShuffleController: ObservableObject {
	@Published private(set) var mode: ShuffleSwitch = .off
	@Published private(set) var locked = false
	@Published private(set) var candidate: TrackGroup?
	@Published private(set) var pressed: ShuffleKey?
	@Published private(set) var lastAnnouncement: String?
	@Published private(set) var displayingVolume = false

	let battery = BatteryNotice()
	private let output: ShuffleOutput
	private let selectionTimeout: Duration
	private weak var vm: MusicPlayerViewModel?
	private weak var settings: AppPreferences?
	private(set) var active = false
	private var holdTask: Task<Void, Never>?
	private var voiceTapTask: Task<Void, Never>?
	private var selectionTask: Task<Void, Never>?
	private var volumeTask: Task<Void, Never>?
	private var held = false
	private var started: ContinuousClock.Instant?
	private var lastMode: PlaybackMode?

	init(
		output: ShuffleOutput? = nil,
		selectionTimeout: Duration = .seconds(7)
	)
	{
		self.output = output ?? SpeechHelper()
		self.selectionTimeout = selectionTimeout
	}

	func attach(_ player: MusicPlayerViewModel, settings: AppPreferences)
	{
		vm = player
		self.settings = settings
		active = true
		if player.is_playing || mode != .off
			|| (player.hasSelection && lastMode == nil)
			|| (lastMode != nil && lastMode != player.playback_mode) {
			mode = player.shuffleEnabled ? .shuffle : .repeatAll
		}
		battery.onLow = { [weak self] in
			self?.announce(nil, cue: "en00")
		}
		battery.is_active = mode != .off
	}

	func detach()
	{
		active = false
		if mode == .off {
			vm?.finishPowerOff()
		}
		battery.is_active = false
		lastMode = vm?.playback_mode
		clearTransient()
	}

	func clearTransient()
	{
		cancelPress()
		cancelSelection()
		voiceTapTask?.cancel()
		voiceTapTask = nil
		volumeTask?.cancel()
		displayingVolume = false
		output.stop()
	}

	func syncMode()
	{
		guard active, let vm, mode != .off || vm.is_playing else {
			return
		}
		mode = vm.shuffleEnabled ? .shuffle : .repeatAll
		battery.is_active = true
	}

	func switchTo(_ newMode: ShuffleSwitch)
	{
		guard active, let vm, mode != newMode else {
			return
		}
		clearTransient()
		if mode == .off {
			vm.finishPowerOff()
		}
		mode = newMode
		battery.is_active = newMode != .off
		settings?.impact(.medium)
		switch newMode {
		case .off:
			vm.fade_out_and_stop()
		case .shuffle:
			vm.playback_mode = .shuffle
			announce("随机播放", cue: "sn02")
		case .repeatAll:
			vm.playback_mode = .repeat_all
			announce("重复播放", cue: "sn03")
		}
	}

	private func canPress(_ key: ShuffleKey) -> Bool
	{
		active && mode != .off && (!locked || key == .center)
	}

	/// The down, up and cancel edges share one clock. Every edge invalidates
	/// the previous hold task, including a drag out or a lost touch.
	func down(_ key: ShuffleKey)
	{
		guard canPress(key), pressed == nil else {
			return
		}
		pressed = key
		started = .now
		held = false
		if candidate != nil {
			scheduleTimeout()
		}
		holdTask = Task { [weak self] in
			do {
				try await Task.sleep(for: key.holdTime)
				while !Task.isCancelled {
					guard self?.holdTick(key) == true else {
						return
					}
					try await Task.sleep(
						for: .milliseconds(150))
				}
			} catch {
				return
			}
		}
	}

	func up(_ key: ShuffleKey)
	{
		guard pressed == key, let started else {
			return
		}
		if !held && started.duration(to: .now) >= key.holdTime {
			_ = holdTick(key)
		}
		let tap = pressed == key && !held && canPress(key) && !locked
		cancelPress()
		if tap {
			shortPress(key)
		}
	}

	func cancelPress(_ key: ShuffleKey? = nil)
	{
		if let key, pressed != key {
			return
		}
		holdTask?.cancel()
		holdTask = nil
		pressed = nil
		started = nil
		held = false
	}

	private func holdTick(_ key: ShuffleKey) -> Bool
	{
		guard pressed == key, canPress(key), let vm else {
			return false
		}
		let first = !held
		held = true
		if first {
			settings?.impact(.medium)
		}

		if candidate != nil {
			// A held selector key is never reinterpreted as a seek after timeout.
			if first && key == .center {
				confirm()
			} else if first && (key == .voice || key == .next) {
				cycle(1)
			} else if first && key == .previous {
				cycle(-1)
			}
			return false
		}
		switch key {
		case .voice:
			voiceTapTask?.cancel()
			voiceTapTask = nil
			guard !vm.songs.isEmpty else {
				noSongs()
				return false
			}
			candidate =
				vm.choices.first(where: {
					$0.id == vm.queue.group.id
				}) ?? vm.choices.first
			announce(candidate?.name, cue: "sn01")
			scheduleTimeout()
			return false
		case .center:
			clearTransient()
			locked.toggle()
			announce(
				locked ? "已锁定" : "已解锁",
				cue: locked ? "sn07" : "sn06")
			return false
		case .next, .previous:
			guard vm.current_song != nil else {
				noSongs()
				return false
			}
			vm.stepTime(key == .next ? 2 : -2, withinTrack: true)
			return key == .next
				? vm.current_time < vm.duration - 0.25
				: vm.current_time > 0
		case .plus, .minus:
			return volume(key, sound: first)
		}
	}

	private func shortPress(_ key: ShuffleKey)
	{
		guard let vm else {
			return
		}
		settings?.impact()
		if candidate != nil {
			switch key {
			case .voice, .next:
				cycle(1)
			case .previous:
				cycle(-1)
			case .center:
				confirm()
			default:
				_ = volume(key, sound: true)
			}
			return
		}
		switch key {
		case .voice:
			voiceTap()
		case .center:
			guard !vm.songs.isEmpty else {
				noSongs()
				return
			}
			vm.play_pause()
		case .next, .previous:
			guard !vm.songs.isEmpty else {
				noSongs()
				return
			}
			output.stop()
			if key == .next {
				vm.next_song()
			} else {
				vm.previous_song()
			}
		case .plus, .minus:
			_ = volume(key, sound: true)
		}
	}

	private func volume(_ key: ShuffleKey, sound: Bool) -> Bool
	{
		guard let vm else {
			return false
		}
		displayingVolume = true
		volumeTask?.cancel()
		volumeTask = Task { [weak self] in
			try? await Task.sleep(for: .seconds(2))
			if !Task.isCancelled {
				self?.displayingVolume = false
			}
		}
		guard vm.source == .local else {
			return false
		}
		let direction: Float = key == .plus ? 1 : -1
		vm.setVolume(vm.current_volume + direction * 0.05)
		if sound && !vm.is_playing {
			announce(nil, cue: "sn00")
		}
		return key == .plus
			? vm.current_volume < vm.volumeLimit
			: vm.current_volume > 0
	}

	private func voiceTap()
	{
		if let existing = voiceTapTask {
			existing.cancel()
			voiceTapTask = nil
			let level = UIDevice.current.batteryLevel
			announce(
				level < 0
					? "无法获取电量"
					: "电池电量百分之\(Int((level * 100).rounded()))"
			)
		} else {
			voiceTapTask = Task { [weak self] in
				try? await Task.sleep(for: .milliseconds(350))
				guard !Task.isCancelled, let self,
					self.canPress(.voice)
				else {
					return
				}
				self.voiceTapTask = nil
				guard let song = self.vm?.current_song else {
					self.noSongs()
					return
				}
				self.announce(song.name + "，" + song.artist)
			}
		}
	}

	private func cycle(_ step: Int)
	{
		guard let vm, let candidate else {
			return
		}
		let lists = vm.choices
		guard !lists.isEmpty else {
			cancelSelection()
			noSongs()
			return
		}
		let current =
			lists.firstIndex(where: { $0.id == candidate.id }) ?? 0
		let next = lists[(current + step + lists.count) % lists.count]
		self.candidate = next
		announce(next.name)
		scheduleTimeout()
	}

	private func confirm()
	{
		guard let vm, let selected = candidate else {
			return
		}
		cancelSelection()
		output.stop()
		guard
			let list = vm.choices.first(where: {
				$0.id == selected.id
			})
		else {
			noSongs()
			return
		}
		if list.id == vm.queue.group.id {
			if !vm.is_playing && !vm.preparing {
				vm.play_pause()
			}
		} else {
			vm.play(list)
		}
	}

	private func scheduleTimeout()
	{
		selectionTask?.cancel()
		let delay = selectionTimeout
		selectionTask = Task { [weak self] in
			try? await Task.sleep(for: delay)
			guard !Task.isCancelled else {
				return
			}
			self?.candidate = nil
			self?.output.stop()
		}
	}

	private func cancelSelection()
	{
		selectionTask?.cancel()
		selectionTask = nil
		candidate = nil
	}

	private func noSongs()
	{
		if case .failed = vm?.libraryState {
			announce("曲库读取失败，请在设置中重试")
		} else {
			announce(
				vm?.libraryState == .loading ? "正在加载歌曲" : "没有歌曲"
			)
		}
	}

	private func announce(_ message: String?, cue: String? = nil)
	{
		guard active, mode != .off, let vm, let settings else {
			return
		}
		if let message {
			lastAnnouncement = message
		}
		output.announce(
			settings.voiceOver ? message : nil,
			cue: settings.sounds ? cue : nil, player: vm)
	}
}
