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

	func seekStep(after duration: Duration) -> TimeInterval
	{
		let seconds = max(.zero, duration - holdTime) / .seconds(1)
		let distance = min(10, 2 + seconds * 2)
		return self == .previous ? -distance : distance
	}
}

@MainActor
final class ShuffleController: ObservableObject {
	@Published private(set) var mode: ShuffleSwitch = .off
	@Published private(set) var locked = false
	@Published private(set) var candidate: TrackGroup?
	@Published private(set) var pressed: ShuffleKey?
	@Published private(set) var lastAnnouncement: String?

	let battery = BatteryNotice()
	private let output: ShuffleOutput
	private let selectionTimeout: Duration
	private weak var vm: MusicPlayerViewModel?
	private weak var settings: AppPreferences?
	private(set) var active = false
	private var holdTask: Task<Void, Never>?
	private var voiceTapTask: Task<Void, Never>?
	private var selectionTask: Task<Void, Never>?
	private var selectionSpeech: UUID?
	private var held = false
	private var started: ContinuousClock.Instant?
	private var seekEntry: String?
	private var lastMode: PlaybackMode?

	init(
		output: ShuffleOutput? = nil,
		selectionTimeout: Duration = .seconds(2)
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
		endSelection()
		cancelPress()
		voiceTapTask?.cancel()
		voiceTapTask = nil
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
			announce(nil, cue: "sn02")
		case .repeatAll:
			vm.playback_mode = .repeat_all
			announce(nil, cue: "sn03")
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
		// A button is still in use until the finger lifts or leaves it.
		selectionTask?.cancel()
		selectionTask = nil
		pressed = key
		started = .now
		seekEntry =
			key == .next || key == .previous
			? vm?.playbackEntry : nil
		held = false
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
		if pressed == key && !held && canPress(key) && !locked {
			shortPress(key)
		}
		cancelPress()
	}

	func cancelPress(_ key: ShuffleKey? = nil)
	{
		guard pressed != nil, key == nil || pressed == key else {
			return
		}
		holdTask?.cancel()
		holdTask = nil
		pressed = nil
		started = nil
		seekEntry = nil
		held = false
		scheduleTimeoutIfIdle()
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

		if candidate != nil
			&& (key == .voice || key == .next || key == .previous) {
			// A held selector key browses once, without starting a seek.
			if first {
				cycle(key == .previous ? -1 : 1)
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
			announceSelection(cue: "sn01")
			return false
		case .center:
			// Only a short press confirms a list. Locking leaves playback alone.
			clearTransient()
			locked.toggle()
			announce(nil, cue: locked ? "sn07" : "sn06")
			return false
		case .next, .previous:
			guard let seekEntry, let started else {
				noSongs()
				return false
			}
			// A boundary consumes this hold. Keep it marked as held until
			// release so the up event cannot also skip a second song.
			return vm.scanTrack(
				by: key.seekStep(
					after: started.duration(to: .now)),
				from: seekEntry)
		case .plus, .minus:
			return volume(key)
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
				_ = volume(key)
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
			_ = volume(key)
		}
	}

	private func volume(_ key: ShuffleKey) -> Bool
	{
		guard let vm else {
			return false
		}
		return vm.adjustVolume(by: key == .plus ? 0.05 : -0.05) {
			if settings?.sounds == true && (held || !vm.is_playing) {
				output.playVolumeStep()
			}
		}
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
			endSelection()
			noSongs()
			return
		}
		let current =
			lists.firstIndex(where: { $0.id == candidate.id }) ?? 0
		let next = lists[(current + step + lists.count) % lists.count]
		self.candidate = next
		announceSelection()
	}

	private func confirm()
	{
		guard let vm, let selected = candidate else {
			return
		}
		endSelection()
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

	private func announceSelection(cue: String? = nil)
	{
		guard let candidate else {
			return
		}
		guard settings?.voiceOver == true else {
			announce(candidate.name, cue: cue)
			return
		}
		// A list can be revisited before its previous speech callback arrives.
		let id = UUID()
		selectionSpeech = id
		announce(candidate.name, cue: cue) { [weak self] in
			guard let self, self.selectionSpeech == id else {
				return
			}
			self.selectionSpeech = nil
			self.scheduleTimeoutIfIdle()
		}
	}

	private func scheduleTimeoutIfIdle()
	{
		guard candidate != nil, pressed == nil, selectionSpeech == nil
		else {
			return
		}
		selectionTask?.cancel()
		let deadline = ContinuousClock.now + selectionTimeout
		selectionTask = Task { [weak self] in
			try? await Task.sleep(
				until: deadline, clock: .continuous)
			guard !Task.isCancelled, let self, self.pressed == nil,
				self.selectionSpeech == nil
			else {
				return
			}
			self.selectionTask = nil
			self.candidate = nil
		}
	}

	private func endSelection()
	{
		selectionTask?.cancel()
		selectionTask = nil
		selectionSpeech = nil
		candidate = nil
		output.stop()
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

	private func announce(
		_ message: String?, cue: String? = nil,
		completion: (() -> Void)? = nil
	)
	{
		guard active, mode != .off, let vm, let settings else {
			completion?()
			return
		}
		if let message {
			lastAnnouncement = message
		}
		output.announce(
			settings.voiceOver ? message : nil,
			cue: settings.sounds ? cue : nil, player: vm,
			completion: completion)
	}
}
