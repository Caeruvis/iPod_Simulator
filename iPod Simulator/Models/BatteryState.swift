//
//  BatteryState.swift
//  iPod Simulator
//
//  Created by 杨哲仁 on 2025/7/23.
//

import Foundation
import UIKit

class BatteryMonitor: ObservableObject {
	@Published var battery_level: Float = UIDevice.current.batteryLevel
	@Published var battery_state: UIDevice.BatteryState = UIDevice.current
		.batteryState
	@Published var is_low_power_mode: Bool = ProcessInfo.processInfo
		.isLowPowerModeEnabled

	private var low_power_mode_observer: NSObjectProtocol?

	var is_charging: Bool {
		battery_state == .charging || battery_state == .full
	}

	init()
	{
		UIDevice.current.isBatteryMonitoringEnabled = true
		NotificationCenter.default.addObserver(
			self,
			selector: #selector(battery_state_did_change),
			name: UIDevice.batteryStateDidChangeNotification,
			object: nil
		)
		NotificationCenter.default.addObserver(
			self,
			selector: #selector(power_state_changed),
			name: Notification.Name
				.NSProcessInfoPowerStateDidChange,
			object: nil)
		NotificationCenter.default.addObserver(
			self,
			selector: #selector(battery_level_did_change),
			name: UIDevice.batteryLevelDidChangeNotification,
			object: nil
		)
	}

	@objc private func battery_level_did_change()
	{
		DispatchQueue.main.async {
			self.objectWillChange.send()
			self.battery_level = UIDevice.current.batteryLevel
		}
	}

	@objc private func battery_state_did_change()
	{
		DispatchQueue.main.async {
			self.battery_state = UIDevice.current.batteryState
			self.objectWillChange.send()
		}
	}

	@objc private func power_state_changed()
	{
		DispatchQueue.main.async {
			self.is_low_power_mode =
				ProcessInfo.processInfo.isLowPowerModeEnabled
		}
	}

	deinit
	{
		NotificationCenter.default.removeObserver(self)
		if let obs = low_power_mode_observer {
			NotificationCenter.default.removeObserver(obs)
		}
	}
}
