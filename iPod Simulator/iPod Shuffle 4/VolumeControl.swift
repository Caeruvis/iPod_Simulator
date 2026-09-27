//
//  VolumeControl.swift
//  iPod Simulator
//
//  Created by 杨哲仁 on 2025/7/21.
//

import SwiftUI
import MediaPlayer
import UIKit

class VolumeController {
    private let volumeView = MPVolumeView(frame: .zero)
    private var volumeSlider: UISlider? {
        volumeView.subviews.first(where: { $0 is UISlider }) as? UISlider
    }

    init() {
        volumeView.isHidden = true
        attachVolumeView()
    }

    private func attachVolumeView() {
        DispatchQueue.main.async {
            guard let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
                  let window = windowScene.windows.first else {
                print("Failed to add MPVolumeView")
                return
            }
            
            if !self.volumeView.isDescendant(of: window) {
                window.addSubview(self.volumeView)
            }
        }
    }

    func increaseVolume(by step: Float = 0.05) {
        adjustVolume(by: step)
    }

    func decreaseVolume(by step: Float = 0.05) {
        adjustVolume(by: -step)
    }

    private func adjustVolume(by step: Float) {
        guard let slider = volumeSlider else {
            print("Cannot find volumeSlider")
            return
        }
        let newValue = min(max(slider.value + step, 0), 1)
        slider.setValue(newValue, animated: false)
        slider.sendActions(for: .valueChanged)
    }
}

