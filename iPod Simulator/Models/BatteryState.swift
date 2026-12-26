//
//  BatteryState.swift
//  iPod Simulator
//
//  Created by 杨哲仁 on 2025/7/23.
//

import Foundation
import UIKit

@MainActor
final class BatteryMonitor: ObservableObject {
	@Published var battery_level: Float = UIDevice.current.batteryLevel
	@Published var battery_state: UIDevice.BatteryState = UIDevice.current
		.batteryState
	@Published var is_low_power_mode: Bool = ProcessInfo.processInfo
		.isLowPowerModeEnabled

	var is_charging: Bool {
		battery_state == .charging || battery_state == .full
	}

	init()
	{
		UIDevice.current.isBatteryMonitoringEnabled = true
		battery_level = UIDevice.current.batteryLevel
		battery_state = UIDevice.current.batteryState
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

	@objc nonisolated private func battery_level_did_change()
	{
		Task { @MainActor [weak self] in
			self?.battery_level = UIDevice.current.batteryLevel
		}
	}

	@objc nonisolated private func battery_state_did_change()
	{
		Task { @MainActor [weak self] in
			self?.battery_state = UIDevice.current.batteryState
		}
	}

	@objc nonisolated private func power_state_changed()
	{
		Task { @MainActor [weak self] in
			self?.is_low_power_mode =
				ProcessInfo.processInfo.isLowPowerModeEnabled
		}
	}

	deinit
	{
		NotificationCenter.default.removeObserver(self)
	}
}
