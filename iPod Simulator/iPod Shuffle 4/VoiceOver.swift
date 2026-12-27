import AVFoundation

@MainActor
protocol ShuffleOutput: AnyObject {
	/// Called once after the cue and all language runs have ended or been stopped.
	func announce(
		_ message: String?, cue: String?, player: MusicPlayerViewModel,
		completion: (() -> Void)?)
	func playVolumeStep()
	func stop()
}

/// All language runs share one volume reduction. An interrupted utterance
/// cannot release the next announcement's volume or start a stale segment.
@MainActor
final class SpeechHelper: NSObject, ShuffleOutput, AVSpeechSynthesizerDelegate {
	private let makeSynthesizer: () -> AVSpeechSynthesizer
	private lazy var synthesizer: AVSpeechSynthesizer = {
		let speech = makeSynthesizer()
		speech.delegate = self
		return speech
	}()
	private lazy var localUsesAppSession =
		synthesizer.usesApplicationAudioSession
	private let sounds = SoundPlayer()
	private var volumeTick: AVAudioPlayer?
	private var active: AVSpeechUtterance?
	private var remaining: ArraySlice<SpeechRun> = []
	private weak var music: MusicPlayerViewModel?
	private var timeout: Task<Void, Never>?
	private var completion: (() -> Void)?

	init(
		makeSynthesizer: @escaping () -> AVSpeechSynthesizer = {
			AVSpeechSynthesizer()
		}
	)
	{
		self.makeSynthesizer = makeSynthesizer
	}

	func announce(
		_ message: String?, cue: String?, player: MusicPlayerViewModel,
		completion: (() -> Void)? = nil
	)
	{
		endAnnouncement()
		guard message != nil || cue != nil else {
			completion?()
			return
		}
		self.completion = completion
		music = player
		player.duck_music_volume()
		timeout = Task { [weak self] in
			// Recover missing delegate events without cutting off long names.
			while !Task.isCancelled {
				try? await Task.sleep(for: .seconds(30))
				guard !Task.isCancelled, let self else {
					return
				}
				if self.active == nil
					|| !self.synthesizer.isSpeaking {
					self.endAnnouncement()
					return
				}
			}
		}
		if let cue {
			sounds.play(cue) { [weak self] in self?.speak(message) }
		} else {
			speak(message)
		}
	}

	private func speak(_ message: String?)
	{
		guard let music, let message, !message.isEmpty else {
			endAnnouncement()
			return
		}
		// MusicKit owns playback. Let the system mix and duck speech in a
		// separate session, keeping the platform default for local tracks.
		let shared = localUsesAppSession && music.source == .local
		if synthesizer.usesApplicationAudioSession != shared {
			synthesizer.usesApplicationAudioSession = shared
		}
		remaining = SpeechRun.split(message)[...]
		speakNext()
	}

	private func speakNext()
	{
		guard let run = remaining.popFirst() else {
			endAnnouncement()
			return
		}
		let utterance = AVSpeechUtterance(string: run.text)
		let base = run.language.split(separator: "-").first ?? ""
		utterance.voice =
			AVSpeechSynthesisVoice(language: run.language)
			?? AVSpeechSynthesisVoice.speechVoices().first {
				$0.language.split(separator: "-").first == base
			}
		utterance.rate = 0.47
		active = utterance
		synthesizer.speak(utterance)
	}

	// A held key repeats every 150 ms. Replay the same short cue without
	// interrupting a title announcement or ducking the music on each step.
	func playVolumeStep()
	{
		if volumeTick == nil {
			volumeTick = SoundPlayer.makePlayer("sn00")
		}
		volumeTick?.currentTime = 0
		volumeTick?.play()
	}

	func stop()
	{
		volumeTick?.stop()
		endAnnouncement()
	}

	private func endAnnouncement()
	{
		let finished = completion
		completion = nil
		remaining = []
		timeout?.cancel()
		timeout = nil
		sounds.stop()
		if active != nil {
			active = nil
			synthesizer.stopSpeaking(at: .immediate)
		}
		music?.restore_music_volume()
		music = nil
		finished?()
	}

	nonisolated func speechSynthesizer(
		_ synthesizer: AVSpeechSynthesizer,
		didCancel utterance: AVSpeechUtterance
	)
	{
		let id = ObjectIdentifier(utterance)
		Task { @MainActor [weak self] in
			if self?.active.map(ObjectIdentifier.init) == id {
				self?.endAnnouncement()
			}
		}
	}

	nonisolated func speechSynthesizer(
		_ synthesizer: AVSpeechSynthesizer,
		didFinish utterance: AVSpeechUtterance
	)
	{
		let id = ObjectIdentifier(utterance)
		Task { @MainActor [weak self] in
			guard let self,
				self.active.map(ObjectIdentifier.init) == id
			else {
				return
			}
			self.active = nil
			self.speakNext()
		}
	}
}
