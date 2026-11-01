//
//  SystemSound.swift
//  iPod Simulator
//
//  Created by 杨哲仁 on 2025/7/28.
//

import Foundation
import AVFoundation

class SoundPlayer {
	private var audio_player: AVAudioPlayer?

	func play_sound(named name: String, with_extension ext: String = "wav")
	{
		if let url = Bundle.main.url(
			forResource: name, withExtension: ext) {
			do {
				audio_player = try AVAudioPlayer(
					contentsOf: url)
				audio_player?.prepareToPlay()
				audio_player?.play()
			} catch {

			}
		}
	}
}
