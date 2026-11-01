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
	private let volume_view = MPVolumeView(frame: .zero)
	private var volume_slider: UISlider? {
		volume_view.subviews.first(where: { $0 is UISlider })
			as? UISlider
	}

	init()
	{
		volume_view.isHidden = true
		attach_volume_view()
	}

	private func attach_volume_view()
	{
		DispatchQueue.main.async {
			guard
				let window_scene = UIApplication.shared
					.connectedScenes.first
					as? UIWindowScene,
				let window = window_scene.windows.first
			else {
				print("Failed to add MPVolumeView")
				return
			}

			if !self.volume_view.isDescendant(of: window) {
				window.addSubview(self.volume_view)
			}
		}
	}

	func increase_volume(by step: Float = 0.05)
	{
		adjust_volume(by: step)
	}

	func decrease_volume(by step: Float = 0.05)
	{
		adjust_volume(by: -step)
	}

	private func adjust_volume(by step: Float)
	{
		guard let slider = volume_slider else {
			print("Cannot find volumeSlider")
			return
		}
		let new_value = min(max(slider.value + step, 0), 1)
		slider.setValue(new_value, animated: false)
		slider.sendActions(for: .valueChanged)
	}
}
