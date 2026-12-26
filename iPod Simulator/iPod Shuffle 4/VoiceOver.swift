import AVFoundation
import NaturalLanguage

@MainActor
protocol ShuffleOutput: AnyObject {
	func announce(
		_ message: String?, cue: String?, player: MusicPlayerViewModel)
	func stop()
}

/// At most one cue and one following utterance. Callbacks from an interrupted
/// utterance must not restore the volume underneath its successor.
@MainActor
final class SpeechHelper: NSObject, ShuffleOutput, AVSpeechSynthesizerDelegate {
	private lazy var synthesizer: AVSpeechSynthesizer = {
		let speech = AVSpeechSynthesizer()
		speech.delegate = self
		return speech
	}()
	private let sounds = SoundPlayer()
	private var active: AVSpeechUtterance?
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
		let utterance = AVSpeechUtterance(string: message)
		let language =
			NLLanguageRecognizer.dominantLanguage(for: message)?
			.rawValue ?? "zh-CN"
		utterance.voice = AVSpeechSynthesisVoice(language: language)
		utterance.rate = 0.47
		active = utterance
		synthesizer.speak(utterance)
	}

	func stop()
	{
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
			if self?.active.map(ObjectIdentifier.init) == id {
				self?.stop()
			}
		}
	}
}
