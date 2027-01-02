import Foundation
import Combine

enum NanoApp: String, CaseIterable, Identifiable {
	case playing = "正在播放"
	case music = "音乐"
	case radio = "收音机"
	case fitness = "健身"
	case clock = "时钟"
	case photos = "照片"
	case podcasts = "Podcast"
	case memos = "语音备忘录"
	case settings = "设置"
	case genius = "Genius 混曲"

	var id: String { rawValue }
}

enum NanoPage: Hashable {
	case app(NanoApp)
	case groups(MusicCategory)
	case songs(TrackGroup)
	case viewer
	case history
	case general, homeSettings, trackInfo, world, stations, laps, mixes

	var fullScreen: Bool {
		switch self {
		case .app(.playing), .app(.radio), .app(.clock), .app(.genius),
			.viewer, .trackInfo:
			true
		default:
			false
		}
	}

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
		case .general:
			"通用"
		case .homeSettings:
			"主屏幕"
		case .trackInfo:
			"专辑"
		case .world:
			"世界时钟"
		case .stations:
			"个人收藏"
		case .laps:
			"单圈成绩"
		case .mixes:
			"Genius 混曲"
		}
	}
}

enum NanoFace: Int, CaseIterable {
	case chronograph, square, classic, digital, matrix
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
	case stopwatch = "秒表"
	case timer = "计时器"
}

/// Dates, not a count of timer callbacks, determine elapsed time across page changes.
struct Stopwatch {
	private(set) var accumulated: TimeInterval = 0
	private(set) var start: Date?
	private(set) var splits: [TimeInterval] = []

	mutating func mark(at now: Date)
	{
		guard start != nil else {
			return
		}
		let elapsed = seconds(at: now)
		if elapsed > (splits.last ?? 0) {
			splits.append(elapsed)
		}
	}

	func lap(_ index: Int) -> TimeInterval
	{
		guard splits.indices.contains(index) else {
			return 0
		}
		return splits[index] - (index > 0 ? splits[index - 1] : 0)
	}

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
	@Published var page: Int
	@Published private(set) var icons: [NanoApp]
	@Published private(set) var smallIcons: Bool
	@Published private(set) var editing = false
	@Published var turns = 0
	@Published var controls = 0
	@Published var radioPanel = 0
	@Published var showControls = true
	@Published var zoomed = false
	@Published var face: NanoFace {
		didSet {
			defaults?.set(face.rawValue, forKey: "nano.clockFace")
		}
	}
	private let defaults: UserDefaults?
	@Published private(set) var path: [NanoPage] = []
	@Published var photo = 0
	@Published var clockMode: ClockMode = .local
	@Published var stopwatch = Stopwatch()
	@Published var countdown = Countdown()
	@Published var alarm = false
	@Published private(set) var geniusCategory = MusicCategory.artists
	@Published private(set) var mixes: [TrackGroup] = []
	@Published var mixPage = 0
	private var countdownTask: Task<Void, Never>?

	init(defaults: UserDefaults? = .standard)
	{
		self.defaults = defaults
		let saved =
			defaults?.stringArray(forKey: "nano.iconOrder") ?? []
		var order = [NanoApp]()
		for app in saved.compactMap(NanoApp.init(rawValue:))
			+ NanoApp.allCases where !order.contains(app) {
			order.append(app)
		}
		icons = order
		let small = defaults?.bool(forKey: "nano.smallIcons") ?? false
		smallIcons = small
		// The music tile is centered between Now Playing and Radio on first use.
		page =
			small || !saved.isEmpty
			? 0 : order.firstIndex(of: .music) ?? 0
		face =
			NanoFace(
				rawValue: defaults?.integer(
					forKey: "nano.clockFace") ?? 0)
			?? .chronograph
	}

	var perPage: Int { smallIcons ? 4 : 1 }
	var pageCount: Int { (icons.count + perPage - 1) / perPage }
	var pageWidth: CGFloat { smallIcons ? 288 : 192 }

	func toggleIconSize()
	{
		let selected = icons.firstIndex(of: .settings) ?? page * perPage
		smallIcons.toggle()
		page = selected / perPage
		defaults?.set(smallIcons, forKey: "nano.smallIcons")
	}

	func toggleEditing()
	{
		editing.toggle()
		if !editing {
			defaults?.set(
				icons.map(\.rawValue), forKey: "nano.iconOrder")
		}
	}

	func moveIcon(_ app: NanoApp, to target: Int)
	{
		guard editing, let from = icons.firstIndex(of: app) else {
			return
		}
		let index = min(icons.count - 1, max(0, target))
		guard from != index else {
			return
		}
		var order = icons
		order.insert(order.remove(at: from), at: index)
		icons = order
		page = index / perPage
	}

	var current: NanoPage? { path.last }
	func open(_ next: NanoPage)
	{
		guard current != next else {
			return
		}

		if next == .app(.playing) {
			controls = 0
			showControls = true
		}
		if next == .viewer {
			zoomed = false
		}
		if next == .app(.radio) {
			radioPanel = 0
		}
		path.append(next)
	}

	func back()
	{
		_ = path.popLast()
	}
	func home()
	{
		if editing {
			toggleEditing()
		}
		path.removeAll()
	}

	func prepareMixes(
		_ category: MusicCategory, player: MusicPlayerViewModel
	)
	{
		if category != geniusCategory {
			geniusCategory = category
			mixPage = 0
		}
		mixes = player.groups(category).filter { group in
			group.indices.contains {
				player.songs.indices.contains($0)
					&& player.songs[$0].canMix
			}
		}
		mixPage = min(max(0, mixes.count - 1), mixPage)
	}

	func playMix(player: MusicPlayerViewModel)
	{
		guard
			let group = player.groups(.artists).first(where: {
				$0.indices.contains(player.current_song_index)
			})
		else {
			return
		}
		mix(group, player: player)
		if player.is_playing {
			controls = 0
		}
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
		if current == .trackInfo {
			back()
		}
		controls = 0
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

	func photosChanged(
		from previous: [MediaResource], to images: [MediaResource]
	)
	{
		if let index = images.position(of: photo, in: previous) {
			photo = index
		} else {
			if current == .viewer {
				back()
			}
			photo = min(photo, max(0, images.count - 1))
		}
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
/// Drag coordinates are local to the LCD, including after a quarter turn.
struct NanoSwipe: Equatable {
	enum Target: Equatable { case idle, pages, back }
	var target: Target = .idle
	var offset: CGFloat = 0

	static func track(
		_ move: CGSize, index: Int, count: Int, width: CGFloat,
		canGoBack: Bool
	) -> Self
	{
		let dx = move.width
		guard abs(dx) > 1.2 * abs(move.height) else {
			return Self()
		}
		if dx > 0, index == 0, canGoBack {
			return Self(target: .back, offset: min(dx, width))
		}
		guard count > 1 else {
			return Self()
		}
		let end =
			(dx < 0 && index >= count - 1) || (dx > 0 && index == 0)
		// Allow overdrag at both limits, without exposing a nonexistent page.
		let offset =
			end
			? dx / (2 + abs(dx) / (width * 0.24))
			: min(width, max(-width, dx))
		return Self(target: .pages, offset: offset)
	}

	/// The removal transition is added to the displacement already under the finger.
	func remainingSlide(width: CGFloat) -> CGFloat
	{
		target == .back ? max(0, width - offset) : width
	}

	func change(predicted: CGFloat, width: CGFloat) -> Int
	{
		guard target != .idle, abs(offset) >= 12 else {
			return 0
		}
		let flick =
			predicted * offset > 0 && abs(predicted) > width * 0.42
		guard flick || abs(offset) >= width * 0.31 else {
			return 0
		}
		return offset < 0 ? 1 : -1
	}
}

extension NanoState {
	func panel(photoCount: Int, lyrics: Bool) -> (index: Int, count: Int)
	{
		switch current {
		case nil:
			(page, pageCount)
		case .app(.playing):
			(controls, lyrics ? 3 : 2)
		case .app(.radio):
			(radioPanel, 2)
		case .app(.genius):
			(mixPage, mixes.count)
		case .app(.clock):
			(
				ClockMode.allCases.firstIndex(of: clockMode)
					?? 0, ClockMode.allCases.count
			)
		case .viewer:
			(photo, photoCount)
		default:
			(0, 1)
		}
	}

	func selectPanel(_ index: Int, photoCount: Int, lyrics: Bool)
	{
		let panels = panel(photoCount: photoCount, lyrics: lyrics)
		guard (0 ..< panels.count).contains(index) else {
			return
		}
		switch current {
		case nil:
			page = index
		case .app(.playing):
			controls = index
			showControls = true
		case .app(.clock):
			clockMode = ClockMode.allCases[index]
		case .app(.radio):
			radioPanel = index
		case .app(.genius):
			mixPage = index
		case .viewer:
			photo = index
			zoomed = false
		default:
			break
		}
	}
}
extension NanoState {
	static func music(in player: MusicPlayerViewModel) -> TrackGroup
	{
		let songs = player.classicTracks.indices.filter {
			player.songs[$0].kind == .music
		}
		return TrackGroup(id: "nano.songs", name: "歌曲", indices: songs)
	}
}

struct NanoSection: Equatable {
	let label: String
	let row: Int

	static func index(_ list: TrackGroup, in songs: [Song]) -> [Self]
	{
		var result: [Self] = []
		var seen = Set<String>()
		var keys = [Character: String]()
		for (row, i) in list.indices.enumerated()
		where songs.indices.contains(i) {
			let first =
				songs[i].name.first { !$0.isWhitespace } ?? "#"
			let label: String
			if let existing = keys[first] {
				label = existing
			} else {
				let text = String(first)
				let latin =
					first.isASCII
					? text
					: text.applyingTransform(
						.toLatin, reverse: false)
						?? text
				let folded = latin.folding(
					options: .diacriticInsensitive,
					locale: nil
				).uppercased()
				label =
					folded.first.map {
						$0.isLetter ? String($0) : "#"
					} ?? "#"
				keys[first] = label
			}
			if seen.insert(label).inserted {
				result.append(Self(label: label, row: row))
			}
		}
		return result
	}

	static func position(at fraction: CGFloat, count: Int) -> Int?
	{
		guard count > 0 else {
			return nil
		}
		return min(
			count - 1,
			Int(min(1, max(0, fraction)) * CGFloat(count)))
	}
}
enum NanoScrub {
	static func fraction(
		x: CGFloat, previousX: CGFloat?, previous: Double,
		rise: CGFloat, width: CGFloat
	) -> Double
	{
		guard width > 0 else {
			return 0
		}
		let precision = rise > 120 ? 0.1 : rise > 58 ? 0.35 : 1
		let result: Double =
			previousX.map {
				previous + Double((x - $0) / width) * precision
			} ?? Double(x / width)
		return min(1, max(0, result))
	}
}
