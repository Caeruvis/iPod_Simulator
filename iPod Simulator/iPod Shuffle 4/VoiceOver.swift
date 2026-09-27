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
    
    public var isSpeakingInfo: Bool = false
    private let synthesizer = AVSpeechSynthesizer()
    private weak var vm: MusicPlayerViewModel?

    var onSpeechFinished: (() -> Void)?
    private var isInterrupting = false

    private override init() {
        super.init()
        synthesizer.delegate = self
    }

    func bindViewModel(_ viewModel: MusicPlayerViewModel) {
        self.vm = viewModel
    }

    func interruptSpeech() {
        guard synthesizer.isSpeaking else { return }
        isInterrupting = true
        synthesizer.stopSpeaking(at: .immediate)
        vm?.restoreMusicVolume()
        isSpeakingInfo = false
        isInterrupting = false
    }

    func speak(_ text: String, rate: Float = 0.45) {
        interruptSpeech()
        vm?.duckMusicVolume(bySpeech: true)

        let language = detectLanguage(for: text) ?? "zh-CN"

        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = AVSpeechSynthesisVoice(language: language)
        utterance.rate = rate
        utterance.preUtteranceDelay = 0.1

        isSpeakingInfo = true

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            self.synthesizer.speak(utterance)
        }
    }


    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didStart utterance: AVSpeechUtterance) {
        vm?.isSpeechActive = true
        isSpeakingInfo = true
        vm?.duckMusicVolume(bySpeech: true)
    }

    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        vm?.isSpeechActive = false
        isSpeakingInfo = false
        vm?.restoreMusicVolume()
    }
    
    private func detectLanguage(for text: String) -> String? {
        let tagger = NSLinguisticTagger(tagSchemes: [.language], options: 0)
        tagger.string = text
        let lang = tagger.dominantLanguage
        return lang
    }
}
