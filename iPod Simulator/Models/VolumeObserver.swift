//
//  VolumeObserver.swift
//  iPod Simulator
//
//  Created by 杨哲仁 on 2025/7/26.
//

import AVFoundation
import Combine

class VolumeObserver: ObservableObject {
    @Published var volume: Float = AVAudioSession.sharedInstance().outputVolume

    private var audioSession = AVAudioSession.sharedInstance()
    private var observation: NSKeyValueObservation?

    init() {
        try? audioSession.setActive(true)
        observation = audioSession.observe(\.outputVolume, options: [.new]) { [weak self] (session, change) in
            if let newValue = change.newValue {
                DispatchQueue.main.async {
                    self?.volume = newValue
                }
            }
        }
    }

    deinit {
        observation?.invalidate()
    }
}
