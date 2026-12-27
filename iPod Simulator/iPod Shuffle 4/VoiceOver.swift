import AVFoundation

@MainActor
protocol ShuffleOutput: AnyObject {
	func announce(
		_ message: String?, cue: String?, player: MusicPlayerViewModel)
	func stop()
}

/// All language runs share one volume reduction. An interrupted utterance
/// cannot release the next announcement's volume or start a stale segment.
@MainActor
final class SpeechHelper: NSObject, ShuffleOutput, AVSpeechSynthesizerDelegate {
	private lazy var synthesizer: AVSpeechSynthesizer = {
		let speech = AVSpeechSynthesizer()
		speech.delegate = self
		return speech
	}()
	private let sounds = SoundPlayer()
	private var active: AVSpeechUtterance?
	private var remaining: ArraySlice<SpeechRun> = []
	private weak var music: MusicPlayerViewModel?
	private var timeout: Task<Void, Never>?

	func announce(
		_ message: String?, cue: String?, player: MusicPlayerViewModel
	)
	{
		stop()
		guard message != nil || cue != nil else {
			return
		}
		music = player
		player.duck_music_volume()
		timeout = Task { [weak self] in
			try? await Task.sleep(for: .seconds(30))
			if !Task.isCancelled {
				self?.stop()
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
		guard let message, !message.isEmpty else {
			stop()
			return
		}
		remaining = SpeechRun.split(message)[...]
		speakNext()
	}

	private func speakNext()
	{
		guard let run = remaining.popFirst() else {
			stop()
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

	func stop()
	{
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
	}

	nonisolated func speechSynthesizer(
		_ synthesizer: AVSpeechSynthesizer,
		didCancel utterance: AVSpeechUtterance
	)
	{
		let id = ObjectIdentifier(utterance)
		Task { @MainActor [weak self] in
			if self?.active.map(ObjectIdentifier.init) == id {
				self?.stop()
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
