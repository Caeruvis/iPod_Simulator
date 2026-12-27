import AVFAudio
import MediaPlayer
import UIKit

/// MusicKit plays through the system output, independently of AVAudioPlayer.
/// Device controls must never write the user's saved local gain while using it.
@MainActor
protocol OutputVolume: AnyObject {
	var level: Float? { get }
	@discardableResult func setLevel(_ value: Float) -> Bool
	func cancel()
}

extension OutputVolume {
	func cancel()
	{}
}

#if targetEnvironment(macCatalyst)
	import CoreAudio

	/// Re-resolve the route on each gesture: the default device can change
	/// while the user connects headphones. Some outputs only expose L and R.
	@MainActor
	final class DeviceOutputVolume: OutputVolume {
		private struct Channel {
			var address: AudioObjectPropertyAddress
			let level: Float
		}
		private struct Route {
			let device: AudioDeviceID
			let channels: [Channel]
			var level: Float { channels.map(\.level).max() ?? 0 }
		}

		private func currentRoute() -> Route?
		{
			var address = AudioObjectPropertyAddress(
				mSelector:
					kAudioHardwarePropertyDefaultOutputDevice,
				mScope: kAudioObjectPropertyScopeGlobal,
				mElement: kAudioObjectPropertyElementMain)
			var device = AudioDeviceID(kAudioObjectUnknown)
			var bytes = UInt32(MemoryLayout<AudioDeviceID>.size)
			guard
				AudioObjectGetPropertyData(
					AudioObjectID(kAudioObjectSystemObject),
					&address, 0, nil, &bytes, &device)
					== noErr, device != kAudioObjectUnknown
			else {
				return nil
			}

			func channel(_ element: UInt32) -> Channel?
			{
				var address = AudioObjectPropertyAddress(
					mSelector:
						kAudioDevicePropertyVolumeScalar,
					mScope: kAudioDevicePropertyScopeOutput,
					mElement: element)
				var value: Float = 0
				var count = UInt32(MemoryLayout<Float>.size)
				var writable = DarwinBoolean(false)
				guard AudioObjectHasProperty(device, &address),
					AudioObjectIsPropertySettable(
						device, &address, &writable)
						== noErr,
					writable.boolValue,
					AudioObjectGetPropertyData(
						device, &address, 0, nil,
						&count, &value) == noErr,
					value.isFinite
				else {
					return nil
				}
				return Channel(address: address, level: value)
			}

			if let master = channel(kAudioObjectPropertyElementMain) {
				return Route(device: device, channels: [master])
			}
			guard let left = channel(1), let right = channel(2)
			else {
				return nil
			}
			return Route(device: device, channels: [left, right])
		}

		var level: Float? { currentRoute()?.level }

		func setLevel(_ value: Float) -> Bool
		{
			guard value.isFinite, let route = currentRoute() else {
				return false
			}
			let levels = Self.balancedLevels(
				route.channels.map(\.level), target: value)
			for (index, var channel) in route.channels.enumerated() {
				var gain = levels[index]
				guard
					AudioObjectSetPropertyData(
						route.device, &channel.address,
						0, nil,
						UInt32(
							MemoryLayout<Float>.size
						), &gain) == noErr
				else {
					return false
				}
			}
			return true
		}

		static func balancedLevels(_ values: [Float], target: Float)
			-> [Float]
		{
			let loudest = values.max() ?? 0
			return values.map {
				target.clamped(to: 0 ... 1)
					* (loudest > 0 ? $0 / loudest : 1)
			}
		}
	}
#elseif targetEnvironment(simulator)
	@MainActor
	final class DeviceOutputVolume: OutputVolume {
		var level: Float? { nil }
		func setLevel(_ value: Float) -> Bool
		{
			false
		}
	}
#else
	@MainActor
	final class DeviceOutputVolume: OutputVolume {
		private weak var control: MPVolumeView?
		private var pending:
			(target: Float, expires: ContinuousClock.Instant)?
		private var visibleSlider: UISlider? {
			guard let control, control.window != nil else {
				return nil
			}
			return control.subviews.compactMap { $0 as? UISlider }
				.first { $0.isEnabled && !$0.isHidden }
		}

		var level: Float? {
			if let pending, pending.expires > .now {
				return pending.target
			}
			return visibleSlider?.value
				?? AVAudioSession.sharedInstance().outputVolume
		}

		/// The first press also brings the standard volume control on screen.
		/// Never replay an old request after a page or source change.
		@discardableResult func attach(_ view: MPVolumeView) -> Bool
		{
			control = view
			guard let slider = visibleSlider else {
				return false
			}
			guard let request = pending else {
				return true
			}
			pending = nil
			if request.expires > .now {
				apply(request.target, to: slider)
			}
			return true
		}

		func cancel()
		{
			pending = nil
			control = nil
		}

		func setLevel(_ value: Float) -> Bool
		{
			guard value.isFinite else {
				return false
			}
			let target = value.clamped(to: 0 ... 1)
			if let slider = visibleSlider {
				pending = nil
				apply(target, to: slider)
			} else {
				pending = (target, .now + .milliseconds(550))
			}
			return true
		}

		// Some routes replace the slider with their name. Keep the actual
		// MPVolumeView in the UI so system control stays available.
		private func apply(_ value: Float, to slider: UISlider)
		{
			slider.setValue(value, animated: false)
			slider.sendActions(for: .valueChanged)
			slider.sendActions(for: .touchUpInside)
		}
	}
#endif

extension MusicPlayerViewModel {
	@discardableResult
	func adjustVolume(by delta: Float) -> Bool
	{
		guard delta.isFinite, delta != 0 else {
			return false
		}
		if source == .appleMusic {
			guard let level = systemVolume.level, level.isFinite
			else {
				return false
			}
			let value = (level + delta).clamped(to: 0 ... 1)
			guard value != level, systemVolume.setLevel(value)
			else {
				return false
			}
			return delta > 0 ? value < 1 : value > 0
		}
		setVolume(current_volume + delta)
		return delta > 0
			? current_volume < volumeLimit : current_volume > 0
	}
}
