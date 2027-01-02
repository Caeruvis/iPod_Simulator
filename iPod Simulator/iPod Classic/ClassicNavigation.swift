import AVFoundation
import SwiftUI

enum MenuState: Hashable {
	case root, music, songs, shuffleSongs, now_playing, video, picture,
		coverflow
	case groups(MusicCategory)
	case tracks(TrackGroup)
	case settings, about
}

enum ClassicNavigationDirection { case forward, backward }

enum ClassicMotion {
	static let video_controls = Animation.easeOut(duration: 0.2)
}

enum PlaybackLayer: String, CaseIterable {
	case info = "歌曲信息"
	case seek = "进度"
	case volume = "音量"
	case shuffle = "随机播放"
	case rating = "评分"
	case lyrics = "歌词"
	case details = "详情"

	// The Classic only displays a Genius slider if the track has Genius metadata.
	func next(extended: Bool, lyrics: Bool) -> Self
	{
		switch self {
		case .info, .volume:
			.seek
		case .seek:
			.shuffle
		case .shuffle:
			.rating
		case .rating:
			lyrics ? .lyrics : (extended ? .details : .info)
		case .lyrics:
			extended ? .details : .info
		case .details:
			.info
		}
	}
}

enum WheelInput: Equatable {
	case menu, center, holdCenter, next, previous, playPause
	case rotate(Int)
}

struct ClassicPage: Equatable {
	let state: MenuState
	var cursor = 0 {
		didSet {
			firstVisible = max(
				0,
				min(
					cursor,
					max(firstVisible, cursor - capacity + 1)
				))
		}
	}
	private(set) var firstVisible = 0
	var capacity: Int {
		switch state {
		case .songs, .tracks:
			4
		default:
			8
		}
	}
	var albumOpen = false
	var albumRow = 0
	var photoOpen = false
}

enum ClassicSetting: String, CaseIterable {
	case shuffle = "随机播放"
	case repeatMode = "重复"
	case extended = "评分与详情"
	case backlight = "背光"
	case eq = "均衡器"
	case limit = "音量限制"
	case language = "语言"
	case library = "曲库与媒体"
	case finish = "机身颜色"
	case appearance = "深色模式"
	case haptics = "触感"
	case sounds = "提示音"
	case voice = "Shuffle 语音播报"
	case about = "关于本机"
}

/// The view and the wheel consult the same page. Views never install callbacks.
@MainActor
final class MenuCase: ObservableObject {
	@Published private(set) var page = ClassicPage(state: .root)
	@Published private(set) var layer: PlaybackLayer = .info
	@Published private(set) var lyricLine = 0
	private var volumeTimeout: Task<Void, Never>?
	private var ratingShortcut = false
	@Published private(set) var navigation_direction:
		ClassicNavigationDirection = .forward
	@Published private(set) var fast_scroll_letter: String?
	@Published private(set) var videoPlayer: AVPlayer?
	@Published private(set) var current_video: MediaResource?
	private var loadingVideo: Task<Void, Never>?
	@Published private(set) var videoControls = false
	@Published private(set) var videoPlaying = false
	@Published var showsLibrary = false
	@Published var extended = false {
		didSet {
			storage?.set(extended, forKey: "classic.extended")
		}
	}
	@Published var english = false {
		didSet {
			storage?.set(english, forKey: "classic.english")
		}
	}
	@Published var backlight = 100 {
		didSet {
			storage?.set(backlight, forKey: "classic.backlight")
		}
	}
	@Published var equalizer = 0 {
		didSet {
			storage?.set(equalizer, forKey: "classic.eq")
		}
	}

	private let storage: UserDefaults?
	private var stack: [ClassicPage] = []
	private var lastStep = Date.distantPast
	private var fastSteps = 0
	private var letterTask: Task<Void, Never>?
	private var videoTask: Task<Void, Never>?
	private var trackID: String?
	private let eqNames = ["关闭", "流行", "摇滚", "古典"]

	init(defaults: UserDefaults? = .standard)
	{
		storage = defaults
		extended = defaults?.bool(forKey: "classic.extended") ?? false
		english = defaults?.bool(forKey: "classic.english") ?? false
		if let value = defaults?.integer(forKey: "classic.backlight"),
			[50, 75, 100].contains(value) {
			backlight = value
		}
		equalizer = (defaults?.integer(forKey: "classic.eq") ?? 0)
			.clamped(to: 0 ... 3)
	}

	var menu_state: MenuState { page.state }
	var selected_index: Int { page.cursor }
	var is_cover_flow_album_open: Bool { page.albumOpen }
	var cover_flow_song_index: Int { page.albumRow }
	var root_items: [String] {
		["音乐", "视频", "照片", "随机播放歌曲", "正在播放", "设置"].map(label)
	}
	var music_items: [String] {
		(["Cover Flow", "歌曲"] + MusicCategory.allCases.map(\.rawValue))
			.map(label)
	}

	var shuffle_items: [String] {
		["开启", "关闭"].map(label)
	}

	func label(_ value: String) -> String
	{
		guard english else {
			return value
		}
		return Self.translations[value] ?? value
	}

	private static let translations = [
		"音乐": "Music", "视频": "Videos", "照片": "Photos",
		"随机播放歌曲": "Shuffle Songs",
		"正在播放": "Now Playing", "设置": "Settings", "歌曲": "Songs",
		"播放列表": "Playlists",
		"艺人": "Artists", "专辑": "Albums", "类型": "Genres",
		"作曲者": "Composers",
		"有声读物": "Audiobooks", "Podcast": "Podcasts", "随机播放": "Shuffle",
		"重复": "Repeat", "背光": "Backlight", "均衡器": "EQ",
		"音量限制": "Volume Limit",
		"语言": "Language", "关于本机": "About", "评分与详情": "Rating & Details",
		"当前设置": "Current setting", "开启": "On", "关闭": "Off", "全部": "All",
		"单曲": "One", "流行": "Pop",
		"摇滚": "Rock",
		"古典": "Classical", "模拟": "Simulated", "歌曲信息": "Song",
		"进度": "Scrub",
		"已暂停": "Paused", "歌词": "Lyrics", "音量": "Volume", "评分": "Rating",
		"详情": "Details",
		"暂无照片": "No Photos",
		"暂无视频": "No Videos", "暂无歌曲": "No Songs", "暂无内容": "No items",
		"曲库与媒体": "Library & Media", "机身颜色": "Finish",
		"深色模式": "Dark Mode",
		"提示音": "Clicker", "触感": "Haptics",
		"Shuffle 语音播报": "Shuffle VoiceOver",
		"银色": "Silver", "石墨": "Graphite", "海蓝": "Ocean", "玫红": "Rose",
		"跟随系统": "System", "浅色": "Light", "深色": "Dark",
		"本地": "Local", "所有歌曲": "All Songs", "系统": "System"
	]

	var title: String { title(for: menu_state) }

	func title(for state: MenuState) -> String
	{
		switch state {
		case .root:
			"iPod"
		case .music:
			label("音乐")
		case .songs:
			label("歌曲")
		case .shuffleSongs:
			label("随机播放")
		case .now_playing:
			label("正在播放")
		case .video:
			label("视频")
		case .picture:
			label("照片")
		case .coverflow:
			"Cover Flow"
		case .groups(let category):
			label(category.rawValue)
		case .tracks(let group):
			group.name
		case .settings:
			label("设置")
		case .about:
			label("关于本机")
		}
	}

	func value(
		for option: ClassicSetting, player: MusicPlayerViewModel,
		preferences: AppPreferences? = nil
	)
		-> String
	{
		switch option {
		case .shuffle:
			label(player.shuffleEnabled ? "开启" : "关闭")
		case .repeatMode:
			label(player.repeatMode.rawValue)
		case .extended:
			label(extended ? "开启" : "关闭")
		case .backlight:
			"\(backlight)% · " + label("模拟")
		case .eq:
			label(eqNames[equalizer]) + " · " + label("模拟")
		case .limit:
			player.source == .local
				? "\(Int((player.volumeLimit * 100).rounded()))%"
				: label("系统")
		case .language:
			english ? "English" : "简体中文"
		case .about, .library:
			"›"
		case .finish:
			label((preferences?.finish ?? .silver).rawValue)
		case .appearance:
			label((preferences?.appearance ?? .system).rawValue)
		case .haptics:
			label(preferences?.haptics == true ? "开启" : "关闭")
		case .sounds:
			label(preferences?.sounds == true ? "开启" : "关闭")
		case .voice:
			label(preferences?.voiceOver == true ? "开启" : "关闭")
		}
	}

	private func changeSetting(
		_ item: ClassicSetting, _ player: MusicPlayerViewModel,
		preferences: AppPreferences?
	)
	{
		switch item {
		case .shuffle:
			player.shuffleEnabled.toggle()
		case .repeatMode:
			player.repeatMode = player.repeatMode.next
		case .extended:
			extended.toggle()
		case .backlight:
			backlight = backlight == 50 ? 100 : backlight - 25
		case .eq:
			equalizer = (equalizer + 1) % eqNames.count
		case .limit:
			guard player.source == .local else {
				player.playbackError = "Apple Music 使用系统音量"
				return
			}
			let current = Int((player.volumeLimit * 100).rounded())
			player.setLimit(
				current <= 40 ? 1 : Float(current - 20) / 100)
		case .language:
			english.toggle()
		case .about:
			navigate(to: .about)
		case .library:
			showsLibrary = true
		case .finish:
			if let preferences {
				let choices = ShellFinish.allCases
				let index =
					choices.firstIndex(
						of: preferences.finish) ?? 0
				preferences.finish =
					choices[(index + 1) % choices.count]
			}
		case .appearance:
			if let preferences {
				let choices = Appearance.allCases
				let index =
					choices.firstIndex(
						of: preferences.appearance) ?? 0
				preferences.appearance =
					choices[(index + 1) % choices.count]
			}
		case .haptics:
			preferences?.haptics.toggle()
		case .sounds:
			preferences?.sounds.toggle()
		case .voice:
			preferences?.voiceOver.toggle()
		}
	}

	func navigate(to state: MenuState, cursor: Int = 0)
	{
		guard state != menu_state else {
			return
		}
		stack.append(page)
		transition(
			to: ClassicPage(state: state, cursor: cursor),
			direction: .forward)
	}

	private func transition(
		to next: ClassicPage, direction: ClassicNavigationDirection
	)
	{
		lastStep = .distantPast
		fastSteps = 0
		hideLetter()
		resetControls()
		navigation_direction = direction
		page = next
	}

	func back()
	{
		if page.albumOpen {
			page.albumOpen = false
		} else if page.photoOpen {
			page.photoOpen = false
		} else if current_video != nil {
			stopVideo()
		} else if let parent = stack.popLast() {
			transition(to: parent, direction: .backward)
		}
	}

	func trackChanged(_ id: String?)
	{
		guard trackID != id else {
			return
		}
		trackID = id
		resetControls()
	}

	private func resetControls()
	{
		volumeTimeout?.cancel()
		layer = .info
		lyricLine = 0
		ratingShortcut = false
	}

	private func showVolume()
	{
		volumeTimeout?.cancel()
		layer = .volume
		volumeTimeout = Task { [weak self] in
			try? await Task.sleep(for: .seconds(2))
			if !Task.isCancelled, self?.layer == .volume {
				self?.layer = .info
			}
		}
	}

	func libraryChanged(_ player: MusicPlayerViewModel)
	{
		// Discard only pages containing obsolete indices.
		if let start = stack.firstIndex(where: {
			if case .tracks = $0.state {
				return true
			}
			return false
		}) {
			stack.removeSubrange(start...)
		}
		if case .tracks = menu_state {
			back()
		}
		for index in stack.indices
		where stack[index].state == .coverflow {
			stack[index].albumOpen = false
			stack[index].albumRow = 0
		}
		if menu_state == .coverflow {
			page.albumOpen = false
			page.albumRow = 0
		}
		normalize(using: player)
	}

	func mediaChanged(
		_ player: MusicPlayerViewModel, previous: [MediaResource],
		page state: MenuState
	)
	{
		guard menu_state == state else {
			return
		}
		let items = state == .video ? player.videos : player.pictures
		if let resource = current_video, !items.contains(resource) {
			stopVideo()
		}
		if let next = items.position(of: page.cursor, in: previous) {
			page.cursor = next
		} else {
			page.photoOpen = false
		}
		normalize(using: player)
	}

	func normalize(using player: MusicPlayerViewModel)
	{
		page.cursor = bounded(page.cursor, count: count(player))
		if player.pictures.isEmpty {
			page.photoOpen = false
		}
		if menu_state == .coverflow, page.albumOpen {
			guard player.albums.indices.contains(page.cursor) else {
				page.albumOpen = false
				return
			}
			page.albumRow = bounded(
				page.albumRow,
				count: player.albums[page.cursor].song_indices
					.count)
		}
	}

	private func count(_ player: MusicPlayerViewModel) -> Int
	{
		switch menu_state {
		case .root:
			root_items.count
		case .music:
			music_items.count
		case .shuffleSongs:
			shuffle_items.count
		case .songs:
			player.songs.count
		case .coverflow:
			player.albums.count
		case .picture:
			player.pictures.count
		case .video:
			player.videos.count
		case .groups(let category):
			player.groups(category).count
		case .tracks(let group):
			group.indices.count
		case .settings:
			ClassicSetting.allCases.count
		case .about, .now_playing:
			0
		}
	}

	private func bounded(_ index: Int, count: Int) -> Int
	{
		min(max(0, index), max(0, count - 1))
	}

	func handle(
		_ input: WheelInput, player: MusicPlayerViewModel,
		preferences: AppPreferences? = nil
	)
	{
		if player.playbackError != nil {
			player.playbackError = nil
		}
		trackChanged(player.playbackEntry)
		switch input {
		case .menu:
			back()
			normalize(using: player)
		case .center:
			center(player, preferences: preferences)
		case .holdCenter:
			if menu_state == .now_playing
				&& player.current_song != nil {
				volumeTimeout?.cancel()
				ratingShortcut = true
				layer = .rating
			} else {
				center(player, preferences: preferences)
			}
		case .rotate(let delta):
			rotate(delta, player)
		case .next, .previous, .playPause:
			if current_video != nil {
				guard videoPlayer != nil else {
					return
				}
				if input == .playPause {
					toggleVideo()
				} else {
					seekVideo(
						seconds: input == .next
							? 10 : -10)
				}
				return
			}
			switch input {
			case .next:
				player.next_song()
			case .previous:
				player.previous_song()
			default:
				player.play_pause()
			}
		}
		trackChanged(player.playbackEntry)
	}

	private func center(
		_ player: MusicPlayerViewModel, preferences: AppPreferences?
	)
	{
		normalize(using: player)
		let index = page.cursor
		switch menu_state {
		case .root:
			switch index {
			case 0:
				navigate(to: .music)
			case 1:
				navigate(to: .video)
			case 2:
				navigate(to: .picture)
			case 3:
				navigate(
					to: .shuffleSongs,
					cursor: player.shuffleEnabled ? 0 : 1)
			case 4:
				navigate(to: .now_playing)
			default:
				navigate(to: .settings)
			}
		case .music:
			if index == 0 {
				navigate(to: .coverflow)
			} else if index == 1 {
				navigate(to: .songs)
			} else {
				navigate(
					to: .groups(
						MusicCategory.allCases[
							index - 2]))
			}
		case .shuffleSongs:
			// Confirming an already enabled mode must preserve album order.
			let enabled = index == 0
			if enabled != player.shuffleEnabled {
				player.shuffleEnabled = enabled
			}
		case .settings:
			changeSetting(
				ClassicSetting.allCases[index], player,
				preferences: preferences)
		case .about:
			back()
		case .picture:
			if player.pictures.indices.contains(index) {
				page.photoOpen = true
			}
		case .video:
			if videoPlayer != nil {
				if videoControls {
					toggleVideo()
				} else {
					showVideoControls()
				}
			} else if current_video == nil
				&& player.videos.indices.contains(index) {
				startVideo(player.videos[index], player: player)
			}
		default:
			if case .failed = player.libraryState {
				player.retry()
				return
			}
			guard !player.songs.isEmpty else {
				return
			}
			openMusicItem(player, index)
		}
	}

	private func openMusicItem(_ player: MusicPlayerViewModel, _ index: Int)
	{
		switch menu_state {
		case .now_playing:
			volumeTimeout?.cancel()
			layer = layer.next(
				extended: extended || ratingShortcut,
				lyrics: player.current_song?.lyrics.isEmpty
					== false)
			if layer == .info {
				resetControls()
			}
		case .songs:
			if player.play(player.classicTracks, position: index) {
				navigate(to: .now_playing)
			}
		case .groups(let category):
			let groups = player.groups(category)
			if groups.indices.contains(index) {
				navigate(to: .tracks(groups[index]))
			}
		case .tracks(let group):
			if player.play(group, position: index) {
				navigate(to: .now_playing)
			}
		case .coverflow:
			guard player.albums.indices.contains(index) else {
				return
			}
			let album = player.albums[index]
			guard page.albumOpen else {
				page.albumOpen = true
				return
			}
			let group = TrackGroup(
				id: "album/" + album.id.uuidString,
				name: album.name,
				indices: album.song_indices)
			if player.play(group, position: page.albumRow) {
				navigate(to: .now_playing)
			}
		default:
			break
		}
	}

	private func rotate(_ delta: Int, _ player: MusicPlayerViewModel)
	{
		guard delta != 0 else {
			return
		}
		if menu_state == .now_playing {
			guard player.current_song != nil else {
				return
			}
			switch layer {
			case .seek:
				player.stepTime(Double(delta) * 5)
			case .volume, .info:
				showVolume()
				player.adjustVolume(by: Float(delta) * 0.05)
			case .shuffle:
				player.shuffleSetting = player.shuffleSetting
					.moving(delta)
			case .rating:
				player.rate(player.currentRating + delta)
			case .lyrics:
				lyricLine = bounded(
					lyricLine + delta,
					count: player.current_song?.lyrics.count
						?? 0)
			case .details:
				break
			}
			return
		}
		if current_video != nil {
			seekVideo(seconds: Double(delta) * 5)
			return
		}
		if page.albumOpen, player.albums.indices.contains(page.cursor) {
			page.albumRow = bounded(
				page.albumRow + delta,
				count: player.albums[page.cursor].song_indices
					.count)
			return
		}
		if menu_state == .songs && player.songs.count > 100
			&& jumpInitial(delta, player) {
			return
		}
		let newIndex = bounded(
			page.cursor + delta, count: count(player))
		if menu_state == .coverflow && newIndex != page.cursor {
			page.albumRow = 0
		}
		page.cursor = newIndex
	}

	private func jumpInitial(_ delta: Int, _ player: MusicPlayerViewModel)
		-> Bool
	{
		let songs = player.songs
		let order = player.classicTracks.indices
		let now = Date()
		fastSteps =
			now.timeIntervalSince(lastStep) < 0.13
			? fastSteps + 1 : 0
		lastStep = now
		guard fastSteps >= 4 else {
			return false
		}
		func initial(_ index: Int) -> String
		{
			String(
				songs[order[index]].name.trimmingCharacters(
					in: .whitespacesAndNewlines
				).prefix(1)
			).uppercased()
		}
		var index = bounded(page.cursor, count: songs.count)
		let letter = initial(index)
		let step = delta.signum()
		while order.indices.contains(index + step)
			&& initial(index) == letter {
			index += step
		}
		if delta < 0 {
			while index > 0 && initial(index - 1) == initial(index) {
				index -= 1
			}
		}
		page.cursor = index
		hideLetter()
		fast_scroll_letter = initial(index)
		letterTask = Task { [weak self] in
			try? await Task.sleep(for: .seconds(1))
			if !Task.isCancelled {
				self?.fast_scroll_letter = nil
			}
		}
		return true
	}

	func hideLetter()
	{
		letterTask?.cancel()
		fast_scroll_letter = nil
	}

	private func startVideo(
		_ resource: MediaResource, player: MusicPlayerViewModel
	)
	{
		current_video = resource
		switch resource {
		case .file(let url):
			playVideo(AVPlayerItem(url: url), player: player)
		case .asset(let asset, _):
			loadingVideo = Task { [weak self, weak player] in
				let item = await PhotoContent.video(asset)
				guard !Task.isCancelled, let self, let player,
					self.current_video == resource,
					self.menu_state == .video,
					player.videos.contains(resource)
				else {
					return
				}
				if let item {
					self.playVideo(item, player: player)
				} else {
					self.stopVideo()
					player.playbackError =
						"视频载入失败，请检查网络与照片访问权限"
				}
			}
		}
	}

	private func playVideo(
		_ item: AVPlayerItem, player: MusicPlayerViewModel
	)
	{
		player.pause()
		videoPlayer = AVPlayer(playerItem: item)
		videoPlayer?.play()
		videoPlaying = true
		showVideoControls()
	}

	private func toggleVideo()
	{
		guard let videoPlayer else {
			return
		}
		if videoPlaying {
			videoPlayer.pause()
		} else {
			if videoPlayer.currentTime()
				>= (videoPlayer.currentItem?.duration
					?? .positiveInfinity) {
				videoPlayer.seek(to: .zero)
			}
			videoPlayer.play()
		}
		videoPlaying.toggle()
		showVideoControls()
	}

	private func seekVideo(seconds: Double)
	{
		guard let videoPlayer else {
			return
		}
		let time = videoPlayer.currentTime().seconds
		let duration = videoPlayer.currentItem?.duration.seconds ?? 0
		guard time.isFinite, duration.isFinite else {
			return
		}
		videoPlayer.seek(
			to: CMTime(
				seconds: (time + seconds).clamped(
					to: 0 ... max(0, duration)),
				preferredTimescale: 600))
		showVideoControls()
	}

	func videoEnded()
	{
		videoPlaying = false
		showVideoControls()
	}

	private func showVideoControls()
	{
		withAnimation(ClassicMotion.video_controls) {
			videoControls = true
		}
		videoTask?.cancel()
		videoTask = Task { [weak self] in
			try? await Task.sleep(for: .seconds(2.5))
			guard !Task.isCancelled else {
				return
			}
			withAnimation(ClassicMotion.video_controls) {
				self?.videoControls = false
			}
		}
	}

	func stopVideo()
	{
		loadingVideo?.cancel()
		loadingVideo = nil
		videoTask?.cancel()
		videoPlayer?.pause()
		videoPlayer = nil
		current_video = nil
		videoPlaying = false
		videoControls = false
	}
}

extension Comparable {
	func clamped(to limits: ClosedRange<Self>) -> Self
	{
		min(max(self, limits.lowerBound), limits.upperBound)
	}
}
