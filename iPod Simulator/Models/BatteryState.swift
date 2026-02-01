//
//  BatteryState.swift
//  iPod Simulator
//
//  Created by 杨哲仁 on 2025/7/23.
//

import Foundation
import UIKit

class BatteryMonitor: ObservableObject {
    @Published var batteryLevel: Float = UIDevice.current.batteryLevel
    @Published var batteryState: UIDevice.BatteryState = UIDevice.current.batteryState
    @Published var isLowPowerMode: Bool = ProcessInfo.processInfo.isLowPowerModeEnabled

    private var lowPowerModeObserver: NSObjectProtocol?

    var isCharging: Bool {
        batteryState == .charging || batteryState == .full
    }

    init() {
        UIDevice.current.isBatteryMonitoringEnabled = true
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(batteryStateDidChange),
            name: UIDevice.batteryStateDidChangeNotification,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(powerStateChanged),
            name: Notification.Name.NSProcessInfoPowerStateDidChange,
            object: nil)
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(batteryLevelDidChange),
            name: UIDevice.batteryLevelDidChangeNotification,
            object: nil
        )
    }
    
    @objc private func batteryLevelDidChange() {
        DispatchQueue.main.async {
            self.objectWillChange.send()
            self.batteryLevel = UIDevice.current.batteryLevel
        }
    }

    @objc private func batteryStateDidChange() {
        DispatchQueue.main.async {
            self.batteryState = UIDevice.current.batteryState
            self.objectWillChange.send()
        }
    }
    
    @objc private func powerStateChanged() {
        DispatchQueue.main.async {
            self.isLowPowerMode = ProcessInfo.processInfo.isLowPowerModeEnabled
        }
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
        if let obs = lowPowerModeObserver {
            NotificationCenter.default.removeObserver(obs)
        }
    }
}
