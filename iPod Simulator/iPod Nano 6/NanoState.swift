import Foundation
import Combine

enum NanoApp: String, CaseIterable, Identifiable {
	case music = "音乐"
	case playing = "正在播放"
	case clock = "时钟"
	case photos = "照片"
	case settings = "设置"
	case radio = "收音机"
	case fitness = "健身"
	case genius = "Genius 混曲"
	case podcasts = "Podcast"
	case memos = "语音备忘录"

	var id: String { rawValue }

	var icon: String {
		switch self {
		case .music:
			"music.note"
		case .playing:
			"play.fill"
		case .clock:
			"clock.fill"
		case .photos:
			"photo.on.rectangle.angled"
		case .settings:
			"gearshape.fill"
		case .radio:
			"radio.fill"
		case .fitness:
			"figure.run"
		case .genius:
			"atom"
		case .podcasts:
			"dot.radiowaves.left.and.right"
		case .memos:
			"waveform"
		}
	}
}

enum NanoPage: Hashable {
	case app(NanoApp)
	case groups(MusicCategory)
	case songs(TrackGroup)
	case viewer
	case history

	var title: String {
		switch self {
		case .app(let app):
			app.rawValue
		case .groups(let category):
			category.rawValue
		case .songs(let group):
			group.name
		case .viewer:
			"照片"
		case .history:
			"运动记录"
		}
	}
}

enum WorldClock {
	static func display(_ date: Date, in zone: TimeZone) -> String
	{
		var calendar = Calendar(identifier: .gregorian)
		calendar.timeZone = zone
		let parts = calendar.dateComponents(
			[.day, .hour, .minute], from: date)
		return String(
			format: "%02d 日  %02d:%02d", parts.day ?? 0,
			parts.hour ?? 0, parts.minute ?? 0)
	}
}

enum ClockMode: String, CaseIterable {
	case local = "时钟"
	case world = "世界"
	case stopwatch = "秒表"
	case timer = "计时器"
}

/// Dates, not a count of timer callbacks, determine elapsed time across page changes.
struct Stopwatch {
	private(set) var accumulated: TimeInterval = 0
	private(set) var start: Date?

	func seconds(at now: Date) -> TimeInterval
	{
		accumulated
			+ (start.map { max(0, now.timeIntervalSince($0)) } ?? 0)
	}

	mutating func toggle(at now: Date)
	{
		if start != nil {
			accumulated = seconds(at: now)
			start = nil
		} else {
			start = now
		}
	}
}

struct Countdown {
	private(set) var duration: TimeInterval = 60
	private(set) var remaining: TimeInterval = 60
	private(set) var deadline: Date?

	func seconds(at now: Date) -> TimeInterval
	{
		guard let deadline else {
			return remaining
		}
		return max(0, deadline.timeIntervalSince(now))
	}

	mutating func set(_ seconds: TimeInterval)
	{
		guard deadline == nil else {
			return
		}
		duration = min(359_999, max(1, seconds))
		remaining = duration
	}

	mutating func toggle(at now: Date)
	{
		if deadline != nil {
			remaining = seconds(at: now)
			deadline = nil
		} else {
			if remaining <= 0 {
				remaining = duration
			}
			deadline = now.addingTimeInterval(remaining)
		}
	}

	mutating func reset()
	{
		deadline = nil
		remaining = duration
	}
}

@MainActor
final class NanoState: ObservableObject {
	@Published var page = 0
	@Published private(set) var path: [NanoPage] = []
	@Published var photo = 0
	@Published var clockMode: ClockMode = .local
	@Published var stopwatch = Stopwatch()
	@Published var countdown = Countdown()
	@Published var alarm = false
	@Published var geniusCategory = MusicCategory.artists
	@Published var musicRow: Int?
	private var countdownTask: Task<Void, Never>?

	static let pages = stride(from: 0, to: NanoApp.allCases.count, by: 4)
		.map {
			Array(NanoApp.allCases.dropFirst($0).prefix(4))
		}

	var current: NanoPage? { path.last }
	func open(_ next: NanoPage)
	{
		guard current != next else {
			return
		}
		if case .songs = next {
			musicRow = nil
		}
		path.append(next)
	}

	func back()
	{
		_ = path.popLast()
	}
	func home()
	{
		path.removeAll()
	}

	func refreshLibrary()
	{
		if let index = path.firstIndex(where: {
			if case .songs = $0 {
				return true
			}
			return false
		}) {
			path.removeSubrange(index...)
		}
		musicRow = nil
	}

	func toggleTimer()
	{
		countdown.toggle(at: .now)
		countdownTask?.cancel()
		alarm = false
		guard let deadline = countdown.deadline else {
			return
		}
		countdownTask = Task { [weak self] in
			try? await Task.sleep(
				for: .seconds(
					max(0, deadline.timeIntervalSinceNow)))
			guard !Task.isCancelled,
				self?.countdown.deadline == deadline
			else {
				return
			}
			self?.countdown.toggle(at: max(deadline, .now))
			self?.alarm = true
		}
	}

	func resetTimer()
	{
		countdownTask?.cancel()
		countdown.reset()
		alarm = false
	}

	func showPhoto(_ index: Int, count: Int)
	{
		guard (0 ..< count).contains(index) else {
			return
		}
		photo = index
		open(.viewer)
	}

	func mix(_ group: TrackGroup, player: MusicPlayerViewModel)
	{
		let indices = group.indices.filter {
			player.songs.indices.contains($0)
				&& player.songs[$0].canMix
		}
		guard !indices.isEmpty else {
			return
		}
		let mix = TrackGroup(
			id: "mix/" + group.id, name: group.name,
			indices: indices.shuffled())
		if player.play(mix) {
			open(.app(.playing))
		}
	}
}
