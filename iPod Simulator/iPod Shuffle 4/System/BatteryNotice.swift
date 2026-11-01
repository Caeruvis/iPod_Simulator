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
	@Published var is_active: Bool = false
	private var battery_observer: NSObjectProtocol?
	var audio_player: AVAudioPlayer?

	init()
	{
		UIDevice.current.isBatteryMonitoringEnabled = true
		start_monitoring()
	}

	deinit
	{
		if let observer = battery_observer {
			NotificationCenter.default.removeObserver(observer)
		}
	}

	private func start_monitoring()
	{
		battery_observer = NotificationCenter.default.addObserver(
			forName: UIDevice.batteryLevelDidChangeNotification,
			object: nil,
			queue: .main
		) { [weak self] _ in
			self?.check_battery_level_and_play_sound_if_needed()
		}

		check_battery_level_and_play_sound_if_needed()
	}

	private func check_battery_level_and_play_sound_if_needed()
	{
		guard is_active else {
			return
		}

		let battery_level = UIDevice.current.batteryLevel
		if battery_level <= 0.2 {
			self.play_low_battery_sound()
		}
	}

	private func play_low_battery_sound()
	{
		guard
			let url = Bundle.main.url(
				forResource: "en00", withExtension: "wav")
		else {
			return
		}
		do {
			audio_player = try AVAudioPlayer(contentsOf: url)
			audio_player?.prepareToPlay()
			audio_player?.play()
		} catch {
			print("Failed to play sound: \(error)")
		}
	}
}
