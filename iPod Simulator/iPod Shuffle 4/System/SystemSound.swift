//
//  SystemSound.swift
//  iPod Simulator
//
//  Created by 杨哲仁 on 2025/7/28.
//

import Foundation
import AVFoundation

class SoundPlayer {
    private var audioPlayer: AVAudioPlayer?

    func playSound(named name: String, withExtension ext: String = "wav") {
        if let url = Bundle.main.url(forResource: name, withExtension: ext) {
            do {
                audioPlayer = try AVAudioPlayer(contentsOf: url)
                audioPlayer?.prepareToPlay()
                audioPlayer?.play()
            } catch {
                
            }
        }
    }
}
