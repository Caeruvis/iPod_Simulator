//
//  VolumeObserver.swift
//  iPod Simulator
//
//  Created by 杨哲仁 on 2025/7/26.
//

import AVFoundation
import Combine

@MainActor
final class VolumeObserver: ObservableObject {
	@Published var volume: Float = AVAudioSession.sharedInstance()
		.outputVolume

	private var audio_session = AVAudioSession.sharedInstance()
	private var observation: NSKeyValueObservation?

	init()
	{
		try? audio_session.setActive(true)
		observation = audio_session.observe(
			\.outputVolume, options: [.new]
		) { @Sendable [weak self] (_, change) in
			if let new_value = change.newValue {
				Task { @MainActor [weak self] in
					self?.volume = new_value
				}
			}
		}
	}

	isolated deinit
	{
		observation?.invalidate()
	}
}
