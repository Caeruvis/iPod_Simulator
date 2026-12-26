import Foundation
import UIKit

@MainActor
final class BatteryNotice {
	private var observer: NSObjectProtocol?
	var onLow: (() -> Void)?
	var is_active = false {
		didSet {
			guard oldValue != is_active else {
				return
			}
			if is_active {
				UIDevice.current.isBatteryMonitoringEnabled =
					true
				observer = NotificationCenter.default
					.addObserver(
						forName: UIDevice
							.batteryLevelDidChangeNotification,
						object: nil, queue: .main
					) { [weak self] _ in
						MainActor.assumeIsolated {
							self?.check(
								UIDevice.current
									.batteryLevel
							)
						}
					}
				check(UIDevice.current.batteryLevel)
			} else {
				if let observer {
					NotificationCenter.default
						.removeObserver(observer)
				}
				observer = nil
				warned = false
			}
		}
	}
	private var warned = false

	func check(_ level: Float)
	{
		guard is_active, level >= 0 else {
			return
		}
		if level > 0.20 {
			warned = false
			return
		}
		guard !warned else {
			return
		}
		warned = true
		onLow?()
	}

	isolated deinit
	{
		if let observer {
			NotificationCenter.default.removeObserver(observer)
		}
	}
}
