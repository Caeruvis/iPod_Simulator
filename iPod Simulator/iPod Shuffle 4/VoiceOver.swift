//
//  VoiceOver.swift
//  iPod Simulator
//
//  Created by 杨哲仁 on 2025/7/22.
//

import Foundation
import AVFoundation
import Combine

class SpeechHelper: NSObject, AVSpeechSynthesizerDelegate {
	static let shared = SpeechHelper()

	public var is_speaking_info: Bool = false
	private let synthesizer = AVSpeechSynthesizer()
	private weak var vm: MusicPlayerViewModel?

	var on_speech_finished: (() -> Void)?
	private var is_interrupting = false

	private override init()
	{
		super.init()
		synthesizer.delegate = self
	}

	func bind_view_model(_ view_model: MusicPlayerViewModel)
	{
		self.vm = view_model
	}

	func interrupt_speech()
	{
		guard synthesizer.isSpeaking else {
			return
		}
		is_interrupting = true
		synthesizer.stopSpeaking(at: .immediate)
		vm?.restore_music_volume()
		is_speaking_info = false
		is_interrupting = false
	}

	func speak(_ text: String, rate: Float = 0.45)
	{
		interrupt_speech()
		vm?.duck_music_volume(by_speech: true)

		let language = detect_language(for: text) ?? "zh-CN"

		let utterance = AVSpeechUtterance(string: text)
		utterance.voice = AVSpeechSynthesisVoice(language: language)
		utterance.rate = rate
		utterance.preUtteranceDelay = 0.1

		is_speaking_info = true

		DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
			self.synthesizer.speak(utterance)
		}
	}

	func speechSynthesizer(
		_ synthesizer: AVSpeechSynthesizer,
		didStart utterance: AVSpeechUtterance
	)
	{
		vm?.is_speech_active = true
		is_speaking_info = true
		vm?.duck_music_volume(by_speech: true)
	}

	func speechSynthesizer(
		_ synthesizer: AVSpeechSynthesizer,
		didFinish utterance: AVSpeechUtterance
	)
	{
		vm?.is_speech_active = false
		is_speaking_info = false
		vm?.restore_music_volume()
	}

	private func detect_language(for text: String) -> String?
	{
		let tagger = NSLinguisticTagger(
			tagSchemes: [.language], options: 0)
		tagger.string = text
		let lang = tagger.dominantLanguage
		return lang
	}
}
