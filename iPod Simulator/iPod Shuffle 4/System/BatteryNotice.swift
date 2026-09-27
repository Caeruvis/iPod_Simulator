//
//  BatteryNotice.swift
//  iPod Simulator
//
//  Created by 杨哲仁 on 2025/7/28.
//

import Foundation
import UIKit
import AVFoundation

class BatteryNotice: ObservableObject {
    @Published var isActive: Bool = false
    private var batteryObserver: NSObjectProtocol?
    var audioPlayer: AVAudioPlayer?

    init() {
        UIDevice.current.isBatteryMonitoringEnabled = true
        startMonitoring()
    }

    deinit {
        if let observer = batteryObserver {
            NotificationCenter.default.removeObserver(observer)
        }
    }

    private func startMonitoring() {
        batteryObserver = NotificationCenter.default.addObserver(
            forName: UIDevice.batteryLevelDidChangeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.checkBatteryLevelAndPlaySoundIfNeeded()
        }
        
        checkBatteryLevelAndPlaySoundIfNeeded()
    }

    private func checkBatteryLevelAndPlaySoundIfNeeded() {
        guard isActive else { return }
        
        let batteryLevel = UIDevice.current.batteryLevel
        if batteryLevel <= 0.2 {
            self.playLowBatterySound()
        }
    }

    private func playLowBatterySound() {
        guard let url = Bundle.main.url(forResource: "en00", withExtension: "wav") else { return }
        do {
            audioPlayer = try AVAudioPlayer(contentsOf: url)
            audioPlayer?.prepareToPlay()
            audioPlayer?.play()
        } catch {
            print("Failed to play sound: \(error)")
        }
    }
}
