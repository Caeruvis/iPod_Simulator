import AVFoundation
import Combine
import CoreMotion
import Foundation

/// The simulator loops local static. Track the position in that loop without recording audio.
struct RadioTimeline {
	static let limit: TimeInterval = 15 * 60
	let start: Date
	private(set) var pausedAt: Date?
	private var lag: TimeInterval = 0

	init(start: Date)
	{
		self.start = start
	}

	func window(at date: Date) -> ClosedRange<TimeInterval>
	{
		let elapsed = max(0, date.timeIntervalSince(start))
		return max(0, elapsed - Self.limit) ... elapsed
	}

	func position(at date: Date) -> TimeInterval
	{
		let range = window(at: date)
		let delay =
			lag
			+ (pausedAt.map { max(0, date.timeIntervalSince($0)) }
				?? 0)
		return max(range.lowerBound, range.upperBound - delay)
	}

	mutating func seek(_ seconds: TimeInterval, at date: Date)
	{
		let range = window(at: date)
		lag =
			range.upperBound
			- min(range.upperBound, max(range.lowerBound, seconds))
		if pausedAt != nil {
			pausedAt = date
		}
	}

	mutating func pause(at date: Date)
	{
		if pausedAt == nil {
			pausedAt = date
		}
	}
	mutating func resume(at date: Date)
	{
		lag = window(at: date).upperBound - position(at: date)
		pausedAt = nil
	}
}

@MainActor
final class RadioTuner: ObservableObject {
	static let band = 875 ... 1080
	@Published private(set) var frequency: Int
	@Published private(set) var favorites: [Int]
	@Published private(set) var playing = false
	@Published private(set) var timeline: RadioTimeline?
	@Published private(set) var error: String?
	private var noise: AVAudioPlayer?
	private let defaults: UserDefaults?

	init(defaults: UserDefaults? = .standard)
	{
		self.defaults = defaults
		frequency =
			(defaults?.object(forKey: "radio.frequency") as? Int
			?? 975).clamped(to: Self.band)
		favorites =
			(defaults?.array(forKey: "radio.favorites") as? [Int]
			?? []).filter(Self.band.contains)
	}

	func tune(_ value: Int)
	{
		let next = value.clamped(to: Self.band)
		guard next != frequency else {
			return
		}
		frequency = next
		if noise != nil {
			let now = Date()
			timeline = RadioTimeline(start: now)
			if !playing {
				timeline?.pause(at: now)
			}
			noise?.currentTime = 0
		}
		defaults?.set(frequency, forKey: "radio.frequency")
		noise?.rate = noiseRate
	}

	func favorite()
	{
		if favorites.contains(frequency) {
			favorites.removeAll { $0 == frequency }
		} else {
			favorites.append(frequency)
			favorites.sort()
		}
		defaults?.set(favorites, forKey: "radio.favorites")
	}

	private var noiseRate: Float { 0.75 + Float(frequency - 875) / 410 }

	func toggle(player: MusicPlayerViewModel)
	{
		if timeline != nil {
			stop()
			return
		}
		error = nil
		do {
			let sound = try AVAudioPlayer(data: Self.staticSample())
			sound.enableRate = true
			sound.rate = noiseRate
			sound.numberOfLoops = -1
			sound.volume = player.current_volume * 0.12
			player.pause()
			guard sound.play() else {
				throw CocoaError(.fileReadCorruptFile)
			}
			noise = sound
			timeline = RadioTimeline(start: .now)
			playing = true
		} catch {
			self.error = "模拟音频无法播放"
		}
	}

	func togglePause(player: MusicPlayerViewModel, at date: Date = .now)
	{
		guard let noise, var clock = timeline else {
			toggle(player: player)
			return
		}
		if playing {
			noise.pause()
			clock.pause(at: date)
			playing = false
		} else {
			clock.resume(at: date)
			alignLoop(clock, at: date)
			player.pause()
			guard noise.play() else {
				stop()
				error = "模拟音频无法播放"
				return
			}
			playing = true
		}
		timeline = clock
	}

	func seek(_ seconds: TimeInterval, at date: Date = .now)
	{
		guard var clock = timeline else {
			return
		}
		clock.seek(seconds, at: date)
		timeline = clock
		alignLoop(clock, at: date)
	}

	private func alignLoop(_ clock: RadioTimeline, at date: Date)
	{
		guard let noise, noise.duration > 0 else {
			return
		}
		let time = clock.position(at: date) * Double(noiseRate)
		noise.currentTime = time.truncatingRemainder(
			dividingBy: noise.duration)
	}

	func updateVolume(_ volume: Float)
	{
		noise?.volume = volume * 0.12
	}

	func stop()
	{
		noise?.stop()
		noise = nil
		timeline = nil
		playing = false
	}

	// One second of quiet, local, mono PCM static. No radio or network stream.
	private static func staticSample() -> Data
	{
		let rate: UInt32 = 22_050
		var bytes = Data("RIFF".utf8)
		func write(_ number: UInt32)
		{
			withUnsafeBytes(of: number.littleEndian) {
				bytes.append(contentsOf: $0)
			}
		}
		write(36 + rate)
		bytes.append(Data("WAVEfmt ".utf8))
		write(16)
		write(0x0001_0001)  // PCM, one channel
		write(rate)
		write(rate)
		write(0x0008_0001)  // block alignment 1, 8-bit unsigned samples
		bytes.append(Data("data".utf8))
		write(rate)
		var generator = SystemRandomNumberGenerator()
		for _ in 0 ..< rate {
			bytes.append(
				UInt8.random(in: 80 ... 176, using: &generator))
		}
		return bytes
	}
}

struct WalkRecord: Codable, Identifiable {
	let id: UUID
	let date: Date
	let duration: TimeInterval
	let steps: Int
	let weight: Int

	// Approximate gross energy for moderate level walking (2024 Adult
	// Compendium, 17190). This is a timed estimate, not sensor-measured energy.
	var kilocalories: Double { 3.8 * Double(weight) * duration / 3600 }
}

/// Only data queries can start the permission flow. Merely opening a page
/// or leaving it must not start a pedometer or request motion access.
@MainActor
protocol StepCounter: AnyObject {
	typealias ResultHandler = @MainActor (Int?) -> Void
	var permission: FitnessLog.Access { get }
	func read(
		from start: Date, to end: Date,
		completion: @escaping ResultHandler)
	func updates(from start: Date, completion: @escaping ResultHandler)
	func stop()
}

@MainActor
final class DeviceStepCounter: StepCounter {
	private lazy var sensor = CMPedometer()
	private var updating = false

	var permission: FitnessLog.Access {
		#if targetEnvironment(macCatalyst) || targetEnvironment(simulator)
			return .unavailable
		#else
			guard CMPedometer.isStepCountingAvailable() else {
				return .unavailable
			}
			switch CMPedometer.authorizationStatus() {
			case .restricted, .denied:
				return .denied
			case .notDetermined:
				return .idle
			case .authorized:
				return .ready
			@unknown default:
				return .unavailable
			}
		#endif
	}

	func read(
		from start: Date, to end: Date,
		completion: @escaping ResultHandler
	)
	{
		sensor.queryPedometerData(from: start, to: end) {
			@Sendable data, _ in
			let total = data?.numberOfSteps.intValue
			Task { @MainActor in completion(total) }
		}
	}

	func updates(from start: Date, completion: @escaping ResultHandler)
	{
		updating = true
		sensor.startUpdates(from: start) { @Sendable data, _ in
			let total = data?.numberOfSteps.intValue
			Task { @MainActor in completion(total) }
		}
	}

	func stop()
	{
		guard updating else {
			return
		}
		updating = false
		sensor.stopUpdates()
	}
}

@MainActor
final class FitnessLog: ObservableObject {
	enum Access: Equatable {
		case idle, waiting, ready, denied, unavailable, failed
	}
	@Published private(set) var access: Access = .idle
	@Published private(set) var steps = 0
	@Published private(set) var records: [WalkRecord] = []
	@Published private(set) var started: Date?
	@Published var weight = 60 {
		didSet {
			defaults?.set(weight, forKey: "walk.kg")
		}
	}
	private var initialSteps = 0
	private var priorDays = 0
	private let sensor: StepCounter
	private let defaults: UserDefaults?
	private var token = UUID()

	init(defaults: UserDefaults? = .standard, sensor: StepCounter? = nil)
	{
		self.defaults = defaults
		self.sensor = sensor ?? DeviceStepCounter()
		if let data = defaults?.data(forKey: "walk.log") {
			records =
				(try? JSONDecoder().decode(
					[WalkRecord].self, from: data)) ?? []
		}
		weight = (defaults?.object(forKey: "walk.kg") as? Int ?? 60)
			.clamped(to: 20 ... 250)
	}

	func refresh(request: Bool = false, now: Date = .now)
	{
		stopUpdates()
		let status = sensor.permission
		guard status == .ready || (status == .idle && request) else {
			access = status
			return
		}
		let today = Calendar.current.startOfDay(for: now)
		let id = token
		access = .waiting
		if let started, started < today {
			// Today's counter resets at midnight. Recover the earlier part of
			// this walk, including time spent on other pages or in the background.
			sensor.read(from: started, to: today) {
				[weak self] count in
				guard let self, self.token == id else {
					return
				}
				guard let count else {
					self.readFailed()
					return
				}
				self.priorDays = max(0, count)
				self.initialSteps = 0
				self.readToday(today, now: now, token: id)
			}
		} else {
			readToday(today, now: now, token: id)
		}
	}

	private func readToday(_ date: Date, now: Date, token id: UUID)
	{
		sensor.read(from: date, to: now) { [weak self] count in
			guard let self, self.token == id else {
				return
			}
			guard let count else {
				self.readFailed()
				return
			}
			self.accept(count)
			self.sensor.updates(from: date) { [weak self] total in
				guard let self, self.token == id else {
					return
				}
				guard let total else {
					self.readFailed()
					return
				}
				if !Calendar.current.isDateInToday(date) {
					self.refresh()
					return
				}
				self.accept(total)
			}
		}
	}

	private func readFailed()
	{
		stopUpdates()
		access = sensor.permission == .denied ? .denied : .failed
	}

	func stopUpdates()
	{
		token = UUID()
		sensor.stop()
	}

	private func accept(_ total: Int)
	{
		steps = max(0, total)
		access = .ready
	}

	func current(at now: Date) -> WalkRecord?
	{
		guard let started else {
			return nil
		}
		return WalkRecord(
			id: UUID(), date: started,
			duration: max(0, now.timeIntervalSince(started)),
			steps: priorDays + max(0, steps - initialSteps),
			weight: weight)
	}

	func toggle(at now: Date)
	{
		guard access == .ready else {
			return
		}
		if let record = current(at: now) {
			started = nil
			records.insert(record, at: 0)
			defaults?.set(
				try? JSONEncoder().encode(records),
				forKey: "walk.log")
		} else {
			started = now
			priorDays = 0
			initialSteps = steps
		}
	}
}
