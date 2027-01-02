import AVFoundation
import Combine
import MediaPlayer
import MusicKit
import Photos
import UIKit

@MainActor
final class MusicPlayerViewModel: NSObject, ObservableObject,
	AVAudioPlayerDelegate
{
	@Published var songs: [Song] = [] {
		willSet {
			resetPlayback()
		}
		didSet {
			catalog.removeAll()
			albums = AlbumGrouping.make_albums(from: songs)
			albumArtworkIndices = albums.compactMap(\.artworkIndex)
			artists = Array(Set(songs.map(\.artist))).sorted()
			allTracks = .all(songs)
			classicTracks = .byTitle(songs)
			artworkIndices = songs.indices.filter {
				songs[$0].hasArtwork
			}
			queue = PlaybackQueue(group: allTracks, cursor: 0)
			duration = max(0, current_song?.duration ?? 1)
			current_time = resumePosition(for: current_song)
			libraryState = songs.isEmpty ? .empty : .ready
		}
	}
	@Published private(set) var albums: [AlbumGroup] = []
	@Published private(set) var artists: [String] = []
	@Published private(set) var playlists: [TrackGroup] = []
	@Published private(set) var pictures: [MediaResource] = []
	@Published private(set) var videos: [MediaResource] = []
	@Published private(set) var photoAccess: PHAuthorizationStatus
	@Published private(set) var loadingPhotos = false
	private let photos: PhotoSource
	private var photoTask: Task<Void, Never>?
	private var openedPhotos = false
	private var localImages: [MediaResource] = []
	private var localVideos: [MediaResource] = []
	private var systemAssets = PhotoIndex()
	@Published private(set) var source: LibrarySource = .local
	@Published private(set) var libraryState: LibraryState = .empty
	@Published private(set) var libraryRevision = 0
	@Published private(set) var authorization: MusicAuthorization.Status
	@Published private(set) var importing = false
	@Published var notice: String?
	@Published var playbackError: String?
	@Published var show_playlist = false
	@Published private(set) var queue = PlaybackQueue(
		group: .all([]), cursor: 0)
	@Published var current_song_index = 0
	@Published private(set) var is_playing = false
	@Published var current_time: TimeInterval = 0
	@Published private(set) var duration: TimeInterval = 1
	@Published private(set) var preparing = false
	@Published private(set) var is_ducked = false
	@Published private(set) var current_volume: Float = 0.8
	@Published private(set) var volumeLimit: Float = 1
	@Published private(set) var ratings: [String: Int] = [:]
	@Published var shuffleSetting: ShuffleSetting = .off {
		didSet {
			guard oldValue != shuffleSetting else {
				return
			}
			queue.resetOrder()
			queue.albumOrder = nil
			if shuffleSetting == .albums {
				queue.arrangeAlbums(albums)
			}
			defaults?.set(
				shuffleSetting.rawValue,
				forKey: "play.shuffleMode")
			defaults?.set(shuffleEnabled, forKey: "play.shuffle")
			applyModes()
		}
	}
	var shuffleEnabled: Bool {
		get {
			shuffleSetting != .off
		}
		set {
			shuffleSetting = newValue ? .songs : .off
		}
	}
	@Published var repeatMode: RepeatMode = .all {
		didSet {
			if oldValue != repeatMode {
				queue.resetOrder()
			}
			defaults?.set(
				repeatMode.rawValue, forKey: "play.repeat")
			applyModes()
		}
	}

	private(set) var allTracks: TrackGroup = .all([])
	private(set) var classicTracks: TrackGroup = .all([])
	private(set) var artworkIndices: [Int] = []
	private(set) var albumArtworkIndices: [Int] = []
	private(set) var player: AVAudioPlayer?
	private(set) var timer: Timer?
	private var accessTask: Task<Void, Never>?
	private var libraryTask: Task<Void, Never>?
	private var musicTask: Task<Void, Never>?
	private var fadeTask: Task<Void, Never>?
	private var musicPrepared = false
	private var resumePoints: [String: Double] = [:]
	private var savedLists: [SavedPlaylist] = []
	private var catalog: [MusicCategory: [TrackGroup]] = [:]
	private let defaults: UserDefaults?
	private let media: LocalMedia
	private let apple: PersonalMusic
	private let cache: AppleMusicCache?
	private static let sourceKey = "library.source"
	let systemVolume: OutputVolume
	private var remoteTargets: [(MPRemoteCommand, Any)] = []
	private var interruptionObserver: NSObjectProtocol?

	override convenience init()
	{
		self.init(
			load_library: true, defaults: .standard, cache: .shared)
	}

	init(
		load_library: Bool, defaults: UserDefaults? = nil,
		media: LocalMedia = .current, service: PersonalMusic? = nil,
		systemVolume: OutputVolume? = nil, photos: PhotoSource? = nil,
		cache: AppleMusicCache? = nil
	)
	{
		let provider = service ?? AppleMusicService()
		let photoProvider = photos ?? PhotosLibrary()
		self.photos = photoProvider
		self.photoAccess = photoProvider.status
		self.apple = provider
		self.cache = cache
		self.systemVolume = systemVolume ?? DeviceOutputVolume()
		self.authorization = provider.authorization
		self.media = media
		self.defaults = defaults
		super.init()
		provider.playbackChanged = { [weak self] in self?.syncMusic() }
		if let defaults {
			shuffleSetting =
				(defaults.object(forKey: "play.shuffleMode")
				as? Int)
				.flatMap(ShuffleSetting.init(rawValue:))
				?? (defaults.bool(forKey: "play.shuffle")
					? .songs : .off)
			repeatMode =
				RepeatMode(
					rawValue: defaults.string(
						forKey: "play.repeat") ?? "")
				?? .all
			ratings =
				defaults.dictionary(forKey: "play.ratings")
				as? [String: Int] ?? [:]
			resumePoints =
				defaults.dictionary(forKey: "play.positions")
				as? [String: Double] ?? [:]
			if let data = defaults.data(forKey: "library.playlists") {
				savedLists =
					(try? JSONDecoder().decode(
						[SavedPlaylist].self, from: data
					)) ?? []
			}
			let savedVolume =
				defaults.object(forKey: "play.volume") as? Float
				?? 0.8
			setLimit(
				defaults.object(forKey: "play.limit") as? Float
					?? 1)
			setVolume(savedVolume)
		}
		if load_library {
			installAudioEvents()
			let saved = defaults?.string(forKey: Self.sourceKey)
			if saved == LibrarySource.appleMusic.rawValue,
				authorization == .authorized {
				load(.appleMusic)
			} else {
				load_songs()
			}
		}
	}

	isolated deinit
	{
		photoTask?.cancel()
		photos.observe(nil)
		accessTask?.cancel()
		libraryTask?.cancel()
		musicTask?.cancel()
		fadeTask?.cancel()
		timer?.invalidate()
		if let interruptionObserver {
			NotificationCenter.default.removeObserver(
				interruptionObserver)
		}
		for (command, target) in remoteTargets {
			command.removeTarget(target)
		}
	}

	var current_song: Song? {
		songs.indices.contains(current_song_index)
			? songs[current_song_index] : nil
	}
	var playbackEntry: String? {
		current_song.map { $0.id + "#\(queue.cursor)" }
	}
	var hasSelection: Bool { player != nil || musicPrepared || preparing }
	var currentRating: Int { current_song.flatMap { ratings[$0.id] } ?? 0 }
	var playback_mode: PlaybackMode {
		get {
			shuffleEnabled
				? .shuffle
				: (repeatMode == .one
					? .repeat_one : .repeat_all)
		}
		set {
			shuffleEnabled = newValue == .shuffle
			repeatMode = newValue == .repeat_one ? .one : .all
		}
	}
	var choices: [TrackGroup] {
		guard !songs.isEmpty else {
			return []
		}
		var lists =
			[allTracks] + playlists.filter { !$0.indices.isEmpty }
		if !queue.group.indices.isEmpty
			&& !lists.contains(where: { $0.id == queue.group.id }) {
			lists.append(queue.group)
		}
		return lists
	}

	func groups(_ category: MusicCategory) -> [TrackGroup]
	{
		if let cached = catalog[category] {
			return cached
		}
		let groups = category.groups(
			in: songs, albums: albums, playlists: playlists)
		catalog[category] = groups
		return groups
	}

	func rate(_ value: Int)
	{
		guard let song = current_song else {
			return
		}
		ratings[song.id] = min(5, max(0, value))
		defaults?.set(ratings, forKey: "play.ratings")
	}

	func savePlaylist(name: String, indices: [Int])
	{
		let title = name.trimmingCharacters(in: .whitespacesAndNewlines)
		let ids = indices.filter(songs.indices.contains).map {
			songs[$0].id
		}
		guard source == .local, !title.isEmpty, !ids.isEmpty else {
			return
		}
		let list = SavedPlaylist(name: title, tracks: ids)
		savedLists.append(list)
		playlists.append(list.resolve(songs))
		catalog[.playlists] = nil
		defaults?.set(
			try? JSONEncoder().encode(savedLists),
			forKey: "library.playlists")
	}

	func load_songs()
	{
		load(.local)
	}
	func retry()
	{
		load(source)
	}

	func checkAuthorization()
	{
		let previous = authorization
		authorization = apple.authorization
		guard authorization != .authorized else {
			return
		}
		if source == .appleMusic {
			load(.local)
			notice = "Apple Music 访问权限已关闭，已切回本地。"
		} else if previous == .authorized {
			Task { [cache] in await cache?.remove() }
		}
	}

	/// A denied request leaves the current local queue and playback untouched.
	func load(_ target: LibrarySource, requestAccess: Bool = false)
	{
		accessTask?.cancel()
		accessTask = nil
		if target == .appleMusic {
			authorization = apple.authorization
			if authorization != .authorized {
				// Keep a pending local scan alive until access is granted.
				accessTask = Task { [weak self, apple] in
					let status =
						requestAccess
							&& apple.authorization
								== .notDetermined
						? await apple.requestAccess()
						: apple.authorization
					guard !Task.isCancelled, let self else {
						return
					}
					self.authorization = status
					guard status == .authorized else {
						self.checkAuthorization()
						self.notice =
							"Apple Music "
							+ status.title
							+ "，可继续使用本地曲库。"
						return
					}
					self.startReading(target)
				}
				return
			}
		}
		startReading(target)
	}

	private func startReading(_ target: LibrarySource)
	{
		libraryTask?.cancel()
		let openingApple =
			target == .appleMusic && source != .appleMusic
		if target == .local || openingApple || libraryState != .ready {
			beginLoad(target)
		}
		if target == .local {
			defaults?.set(target.rawValue, forKey: Self.sourceKey)
		}
		libraryTask = Task { [weak self, apple, media, cache] in
			do {
				try Task.checkCancellation()
				if target == .local {
					if apple.authorization != .authorized {
						await cache?.remove()
					}
					let data = try await media.load()
					try Task.checkCancellation()
					self?.install(data, source: .local)
					return
				}

				if openingApple {
					if let cached = await cache?.read(),
						self?.canUseAppleMusic() == true {
						self?.install(
							cached,
							source: .appleMusic)
					}
					// Local images and videos are independent of the music source.
					if let files = try? await media.load(
						includeAudio: false),
						!Task.isCancelled {
						self?.installFiles(files)
					}
				}
				guard self?.canUseAppleMusic() == true else {
					return
				}
				let data = try await apple.library()
				guard let self, self.canUseAppleMusic() else {
					return
				}
				await self.applyAppleLibrary(
					data, background: openingApple)
			} catch {
				guard !Task.isCancelled else {
					return
				}
				if target == .appleMusic {
					guard self?.canUseAppleMusic() == true
					else {
						return
					}
					if self?.libraryState == .ready {
						self?.notice =
							"Apple Music 更新失败，已保留当前曲库。"
						return
					}
				}
				self?.libraryState = .failed(
					target == .local
						? "本地曲库读取失败"
						: "Apple Music 曲库读取失败")
				self?.notice = error.localizedDescription
			}
		}
	}

	private func canUseAppleMusic() -> Bool
	{
		guard !Task.isCancelled, source == .appleMusic else {
			return false
		}
		guard apple.authorization == .authorized else {
			checkAuthorization()
			return false
		}
		return true
	}

	private func applyAppleLibrary(
		_ data: LibrarySnapshot, background: Bool
	) async
	{
		if libraryState == .ready {
			notice = data.warning
			// An explicit retry can show the readable part of an incomplete library.
			if background && data.warning != nil {
				return
			}
			if matchesLibrary(data) {
				if !background {
					await cache?.save(data)
				}
				return
			}
			// The player queue still indexes the displayed snapshot. Keep it stable
			// even if the user has paused or is still preparing the first track.
			if background && (hasSelection || current_time > 0) {
				await cache?.save(data)
				return
			}
		}
		install(data, source: .appleMusic)
		await cache?.save(data)
	}

	// MusicKit identity alone does not capture edits to tags or cover art.
	private func matchesLibrary(_ data: LibrarySnapshot) -> Bool
	{
		playlists == data.playlists
			&& songs.elementsEqual(data.songs) { a, b in
				a.id == b.id && a.name == b.name
					&& a.artist == b.artist
					&& a.duration == b.duration
					&& a.album == b.album
					&& a.albumArtist == b.albumArtist
					&& a.genre == b.genre
					&& a.composer == b.composer
					&& a.libraryTrack == b.libraryTrack
					&& a.musicArtwork == b.musicArtwork
					&& a.musicItem?.playParameters
						== b.musicItem?.playParameters
			}
	}

	func waitForLibrary() async
	{
		await accessTask?.value
		await libraryTask?.value
	}
	func waitForPlayback() async
	{
		await musicTask?.value
	}

	private func beginLoad(_ target: LibrarySource)
	{
		notice = nil
		playbackError = nil
		songs = []
		setSource(target)
		playlists = []
		libraryState = .loading
		libraryRevision += 1
	}

	func install(_ data: LibrarySnapshot, source: LibrarySource)
	{
		songs = data.songs
		setSource(source)
		playbackError = nil
		if source == .local {
			installFiles(data)
			playlists =
				savedLists.map { $0.resolve(songs) }
				+ data.playlists
		} else {
			defaults?.set(source.rawValue, forKey: Self.sourceKey)
			playlists = data.playlists
		}
		notice = data.warning
		libraryRevision += 1
	}

	func importFiles(_ urls: [URL], kind: MediaKind) async
	{
		guard !importing, !urls.isEmpty else {
			return
		}
		importing = true
		defer {
			importing = false
		}
		do {
			let skipped = try await media.importFiles(
				urls, kind: kind)
			if skipped.count < urls.count {
				if kind == .photo || kind == .video {
					let data = try await media.load(
						includeAudio: false)
					installFiles(data)
				} else {
					load(.local)
					await waitForLibrary()
				}
			}
			if !skipped.isEmpty {
				notice = "\(skipped.count) 个文件未导入，请检查格式和访问权限。"
			}
		} catch {
			notice = error.localizedDescription
		}
	}

	private func installFiles(_ data: LibrarySnapshot)
	{
		localImages = data.pictures.map(MediaResource.file)
		localVideos = data.videos.map(MediaResource.file)
		publishMedia()
	}

	private func publishMedia()
	{
		let images = localImages + systemAssets.images
		let movies = localVideos + systemAssets.videos
		guard pictures != images || videos != movies else {
			return
		}
		pictures = images
		videos = movies
	}

	/// Called only on entering a media page or explicitly requesting access.
	func openPhotos(forceRefresh: Bool = false)
	{
		guard !loadingPhotos else {
			return
		}
		// Both browsers share the same live index. PhotoKit notifies us of edits.
		if openedPhotos, !forceRefresh, photos.status == photoAccess,
			photoAccess != .notDetermined {
			return
		}
		openedPhotos = true
		refreshPhotos(request: true)
	}

	func checkPhotoAccess()
	{
		let status = photos.status
		guard openedPhotos else {
			if photoAccess != status {
				photoAccess = status
			}
			return
		}
		// A pending system prompt can itself cause a foreground transition.
		// Revocation, however, takes effect even while an index read is running.
		if status != photoAccess
			&& !(loadingPhotos && photoAccess == .notDetermined
				&& status.permitsReading) {
			refreshPhotos()
		} else if status == .limited && !loadingPhotos {
			refreshPhotos()
		}
	}

	func waitForPhotos() async
	{
		await photoTask?.value
	}

	private func refreshPhotos(request: Bool = false)
	{
		photoTask?.cancel()
		let status = photos.status
		if !status.permitsReading
			|| (status == .limited && photoAccess == .authorized) {
			photos.observe(nil)
			systemAssets = PhotoIndex()
			publishMedia()
		}
		photoAccess = status
		guard
			status.permitsReading
				|| (request && status == .notDetermined)
		else {
			loadingPhotos = false
			return
		}
		loadingPhotos = true
		photoTask = Task { [weak self, photos] in
			let allowed =
				status == .notDetermined
				? await photos.request() : status
			guard !Task.isCancelled, let self else {
				return
			}
			self.photoAccess = allowed
			guard allowed.permitsReading else {
				self.loadingPhotos = false
				return
			}
			photos.observe { [weak self] in self?.refreshPhotos() }
			let index = await photos.assets()
			guard !Task.isCancelled else {
				return
			}
			guard photos.status == allowed else {
				self.refreshPhotos()
				return
			}
			self.systemAssets = index
			self.publishMedia()
			self.loadingPhotos = false
		}
	}

	private func resetPlayback()
	{
		cancelFade()
		savePosition()
		cancelMusic()
		stopTimer()
		player?.stop()
		player = nil
		current_song_index = 0
		current_time = 0
		duration = 1
		is_playing = false
		is_ducked = false
		if source == .local && interruptionObserver != nil {
			MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
		}
	}

	private func normalize() -> Bool
	{
		guard !songs.isEmpty else {
			resetPlayback()
			return false
		}
		if !songs.indices.contains(current_song_index) {
			current_song_index = 0
		}
		if queue.index != current_song_index {
			queue = PlaybackQueue(
				group: allTracks, cursor: current_song_index)
		}
		return true
	}

	@discardableResult
	func load_current_song() -> Bool
	{
		guard normalize() else {
			return false
		}
		return select(queue, play: false)
	}

	@discardableResult
	func play_song(at index: Int) -> Bool
	{
		play(allTracks, position: index)
	}

	@discardableResult
	func play(_ group: TrackGroup, position: Int = 0) -> Bool
	{
		guard group.indices.indices.contains(position),
			group.indices.allSatisfy(songs.indices.contains)
		else {
			return false
		}
		let next = PlaybackQueue(group: group, cursor: position)
		if next.index == current_song_index,
			current_song?.allowsResume == true,
			player != nil, queue.group == group {
			if !is_playing {
				play_pause()
			}
			return is_playing
		}
		return select(next, play: true)
	}

	private func select(
		_ candidateQueue: PlaybackQueue, play: Bool,
		restart: Bool = false
	) -> Bool
	{
		var next = candidateQueue
		if shuffleSetting == .albums && next.albumOrder == nil {
			next.arrangeAlbums(albums)
		}
		guard let index = next.index, songs.indices.contains(index)
		else {
			return false
		}
		let song = songs[index]
		cancelFade()
		playbackError = nil
		if source == .appleMusic {
			prepareMusic(next, play: play)
			return true
		}

		// Prepare the candidate before publishing any selection. A bad file
		// cannot take ownership of the previous song's player or timer.
		guard let url = song.url,
			let candidate = try? AVAudioPlayer(contentsOf: url),
			candidate.duration > 0, candidate.prepareToPlay()
		else {
			playbackError = "无法解码「\(song.name)」"
			return false
		}
		candidate.volume = effectiveVolume
		candidate.currentTime =
			restart
			? 0 : min(resumePosition(for: song), candidate.duration)
		let wasPlaying = player?.isPlaying == true
		if play && !wasPlaying {
			activatePlaybackSession()
		}
		player?.pause()
		if play && !candidate.play() {
			if wasPlaying {
				is_playing = player?.play() == true
			}
			if !is_playing {
				stopTimer()
			}
			playbackError = "无法播放「\(song.name)」"
			publishNowPlaying()
			return false
		}
		savePosition()
		stopTimer()
		player?.stop()
		player = candidate
		candidate.delegate = self
		queue = next
		current_song_index = index
		duration = candidate.duration
		current_time = candidate.currentTime
		is_playing = candidate.isPlaying
		if is_playing {
			startTimer()
		}
		publishNowPlaying()
		return true
	}

	func play_pause()
	{
		if is_playing || preparing {
			pause()
			return
		}
		guard normalize() else {
			return
		}
		playbackError = nil
		if source == .appleMusic {
			if musicPrepared {
				resumeMusic()
			} else {
				prepareMusic(
					queue, play: true,
					startTime: current_time < duration
						? current_time : 0)
			}
			return
		}
		guard let player else {
			_ = select(queue, play: true)
			return
		}
		activatePlaybackSession()
		if current_time >= duration {
			seek(to: 0)
		}
		is_playing = player.play()
		if is_playing {
			startTimer()
		} else {
			playbackError = "当前曲目无法播放"
		}
		publishNowPlaying()
	}

	func pause()
	{
		cancelFade()
		if preparing {
			cancelMusic()
			stopTimer()
		}
		if musicPrepared {
			apple.pause()
			syncMusic()
		}
		player?.pause()
		if let player {
			current_time = player.currentTime
		}
		is_playing = false
		if !musicPrepared {
			stopTimer()
		}
		savePosition()
		publishNowPlaying()
	}

	func play_from_beginning()
	{
		guard normalize() else {
			return
		}
		if player == nil && !musicPrepared {
			_ = select(queue, play: true, restart: true)
			return
		}
		seek(to: 0)
		if !is_playing {
			play_pause()
		}
	}

	func next_song()
	{
		advance(forward: true)
	}
	func previous_song()
	{
		if (player?.currentTime ?? current_time) > 10 {
			seek(to: 0)
		} else {
			advance(forward: false)
		}
	}

	private func adjacentQueue(forward: Bool) -> PlaybackQueue?
	{
		var next = queue
		guard
			next.move(
				forward: forward, shuffle: shuffleEnabled,
				repeating: repeatMode)
		else {
			return nil
		}
		return next
	}

	private func advance(forward: Bool, finished: Bool = false)
	{
		guard normalize(), !preparing else {
			return
		}
		guard let next = adjacentQueue(forward: forward) else {
			if finished {
				is_playing = false
				stopTimer()
				current_time = duration
				publishNowPlaying()
			} else if !forward {
				seek(to: 0)
			}
			return
		}
		let success = select(
			next, play: finished || is_playing,
			restart: next.index == queue.index)
		if finished && !success {
			stopTimer()
			is_playing = false
			current_time = duration
			publishNowPlaying()
		}
	}

	func seek(to time: TimeInterval)
	{
		guard time.isFinite, normalize(), !preparing else {
			return
		}
		if source == .local && player == nil && !load_current_song() {
			return
		}
		let target = min(max(0, time), duration)
		if musicPrepared {
			apple.seek(target)
		}
		player?.currentTime = target
		current_time = target
		savePosition()
		publishNowPlaying()
	}

	func stepTime(_ seconds: TimeInterval, withinTrack: Bool = false)
	{
		let end =
			withinTrack && is_playing
			? max(0, duration - 0.25) : duration
		let target = min(end, max(0, current_time + seconds))
		if withinTrack && target == end && is_playing {
			pause()
		}
		seek(to: target)
	}

	/// Shuffle scans only the entry that was under the finger at touch-down.
	/// Crossing a boundary consumes the hold, including an automatic handoff.
	func scanTrack(by seconds: TimeInterval, from entry: String) -> Bool
	{
		if musicPrepared {
			syncMusic()
		}
		guard !preparing, playbackEntry == entry, seconds.isFinite,
			seconds != 0, duration > 0
		else {
			return false
		}
		let target = (player?.currentTime ?? current_time) + seconds
		if seconds > 0 && target >= duration {
			if let next = adjacentQueue(forward: true) {
				_ = select(
					next, play: is_playing, restart: true)
			} else {
				pause()
				seek(to: duration)
			}
			return false
		}
		seek(to: max(0, target))
		return target > 0
	}

	func setVolume(_ value: Float)
	{
		guard value.isFinite else {
			return
		}
		current_volume = min(volumeLimit, max(0, value))
		player?.volume = effectiveVolume
		defaults?.set(current_volume, forKey: "play.volume")
	}

	func setLimit(_ value: Float)
	{
		guard value.isFinite else {
			return
		}
		volumeLimit = min(1, max(0.1, value))
		defaults?.set(volumeLimit, forKey: "play.limit")
		if current_volume > volumeLimit {
			setVolume(volumeLimit)
		}
	}

	private var effectiveVolume: Float {
		is_ducked ? current_volume * 0.18 : current_volume
	}

	func duck_music_volume()
	{
		guard !is_ducked else {
			return
		}
		is_ducked = true
		player?.setVolume(effectiveVolume, fadeDuration: 0.08)
	}

	func restore_music_volume()
	{
		guard is_ducked else {
			return
		}
		is_ducked = false
		player?.setVolume(current_volume, fadeDuration: 0.12)
	}

	/// The fade belongs to the current player. Neither a rapid power cycle nor
	/// a new track can leave a delayed pause behind.
	func fade_out_and_stop(duration: TimeInterval = 0.15)
	{
		cancelFade()
		restore_music_volume()
		guard let player, is_playing, duration.isFinite, duration > 0,
			player.duration - player.currentTime > duration + 0.1
		else {
			pause()
			return
		}
		let id = ObjectIdentifier(player)
		player.setVolume(0, fadeDuration: duration)
		fadeTask = Task { [weak self] in
			try? await Task.sleep(for: .seconds(duration))
			guard !Task.isCancelled,
				self?.player.map(ObjectIdentifier.init) == id
			else {
				return
			}
			self?.pause()
		}
	}

	func finishPowerOff()
	{
		if fadeTask != nil {
			pause()
		}
	}

	private func cancelFade()
	{
		guard let fadeTask else {
			return
		}
		fadeTask.cancel()
		self.fadeTask = nil
		player?.setVolume(effectiveVolume, fadeDuration: 0)
	}

	private func resumePosition(for song: Song?) -> TimeInterval
	{
		guard let song, song.allowsResume else {
			return 0
		}
		return resumePoints[song.id] ?? 0
	}

	func savePosition()
	{
		guard let song = current_song, song.allowsResume else {
			return
		}
		let value = current_time < duration - 0.5 ? current_time : 0
		resumePoints[song.id] = value
		defaults?.set(resumePoints, forKey: "play.positions")
	}

	private func startTimer()
	{
		stopTimer()
		let timer = Timer(timeInterval: 0.25, repeats: true) {
			[weak self] _ in
			MainActor.assumeIsolated { self?.tick() }
		}
		RunLoop.main.add(timer, forMode: .common)
		self.timer = timer
	}

	private func tick()
	{
		if musicPrepared {
			syncMusic()
		} else if let player, player.isPlaying {
			let previous = Int(current_time / 5)
			current_time = min(player.currentTime, duration)
			if previous != Int(current_time / 5) {
				savePosition()
			}
		}
	}

	private func stopTimer()
	{
		timer?.invalidate()
		timer = nil
	}

	nonisolated func audioPlayerDidFinishPlaying(
		_ player: AVAudioPlayer, successfully flag: Bool
	)
	{
		let id = ObjectIdentifier(player)
		Task { @MainActor [weak self] in
			guard let self,
				self.player.map(ObjectIdentifier.init) == id,
				self.is_playing
			else {
				return
			}
			if self.fadeTask != nil {
				self.pause()
				return
			}
			self.current_time = self.duration
			self.savePosition()
			if flag {
				self.advance(forward: true, finished: true)
			} else {
				self.decodeFailed(id)
			}
		}
	}

	nonisolated func audioPlayerDecodeErrorDidOccur(
		_ player: AVAudioPlayer, error: Error?
	)
	{
		let id = ObjectIdentifier(player)
		Task { @MainActor [weak self] in self?.decodeFailed(id) }
	}

	private func decodeFailed(_ id: ObjectIdentifier)
	{
		guard player.map(ObjectIdentifier.init) == id else {
			return
		}
		pause()
		player = nil
		playbackError = "音频解码中断，请另选曲目"
	}

	// MARK: MusicKit

	private func applyModes()
	{
		guard musicPrepared else {
			return
		}
		apple.setModes(
			shuffle: shuffleSetting == .songs,
			repeatMode: repeatMode, albumOrder: queue.albumOrder)
	}

	private func cancelMusic()
	{
		musicTask?.cancel()
		if musicPrepared || preparing {
			apple.stop()
		}
		preparing = false
		musicPrepared = false
	}

	private func prepareMusic(
		_ next: PlaybackQueue, play: Bool, startTime: TimeInterval = 0
	)
	{
		let items = next.group.indices.map { songs[$0] }
		let previous = musicTask
		cancelMusic()
		stopTimer()
		preparing = true
		is_playing = false
		musicTask = Task { [weak self, apple] in
			await previous?.value
			guard !Task.isCancelled else {
				return
			}
			do {
				try await apple.prepare(
					items, startingAt: next.cursor)
				guard !Task.isCancelled, let self else {
					apple.stop()
					return
				}
				self.musicPrepared = true
				var selected = next
				if self.shuffleSetting != .albums {
					selected.albumOrder = nil
				} else if selected.albumOrder == nil {
					selected.arrangeAlbums(self.albums)
				}
				apple.setModes(
					shuffle: self.shuffleSetting == .songs,
					repeatMode: self.repeatMode,
					albumOrder: selected.albumOrder)
				if startTime > 0 {
					apple.seek(startTime)
				}
				if play {
					try await apple.play()
				}
				guard !Task.isCancelled else {
					apple.stop()
					return
				}
				self.queue = selected
				self.current_song_index = selected.index ?? 0
				self.current_time = 0
				self.duration = self.current_song?.duration ?? 0
				self.preparing = false
				self.syncMusic()
				self.startTimer()
			} catch {
				guard !Task.isCancelled else {
					apple.stop()
					return
				}
				self?.musicFailed(error)
			}
		}
	}

	private func resumeMusic()
	{
		preparing = true
		musicTask = Task { [weak self, apple] in
			do {
				try await apple.play()
				guard !Task.isCancelled else {
					apple.stop()
					return
				}
				self?.preparing = false
				self?.syncMusic()
			} catch {
				guard !Task.isCancelled else {
					return
				}
				self?.musicFailed(error)
			}
		}
	}

	private func musicFailed(_ error: Error)
	{
		apple.stop()
		stopTimer()
		musicPrepared = false
		preparing = false
		is_playing = false
		playbackError =
			"Apple Music 无法播放 · " + error.localizedDescription
	}

	func syncMusic()
	{
		guard musicPrepared, !preparing else {
			return
		}
		let snapshot = apple.snapshot()
		// A handoff may publish a new time before it has a usable current entry.
		// Advance the identity, duration and clock together when the entry arrives.
		if let pos = snapshot.position,
			queue.group.indices.indices.contains(pos) {
			let changed = queue.cursor != pos
			if changed {
				queue.cursor = pos
				current_song_index = queue.group.indices[pos]
				duration = current_song?.duration ?? 0
			}
			if snapshot.time.isFinite {
				let progress = min(
					max(0, snapshot.time),
					duration > 0
						? duration
						: .greatestFiniteMagnitude)
				if current_time != progress {
					current_time = progress
				}
			} else if changed {
				current_time = 0
			}
		}
		if is_playing != snapshot.playing {
			is_playing = snapshot.playing
		}
	}

	// MARK: Audio session and lock screen

	private func activatePlaybackSession()
	{
		let session = AVAudioSession.sharedInstance()
		try? session.setCategory(.playback, mode: .default)
		try? session.setActive(true)
	}

	private func installAudioEvents()
	{
		let session = AVAudioSession.sharedInstance()
		try? session.setCategory(.playback)
		interruptionObserver = NotificationCenter.default.addObserver(
			forName: AVAudioSession.interruptionNotification,
			object: session, queue: .main
		) { [weak self] notification in
			guard
				let value = notification.userInfo?[
					AVAudioSessionInterruptionTypeKey]
					as? UInt,
				let type = AVAudioSession.InterruptionType(
					rawValue: value)
			else {
				return
			}
			MainActor.assumeIsolated {
				guard let self else {
					return
				}
				// An interruption is not a user pause. MusicKit reports
				// its own interruptions and any subsequent resumption.
				if self.source == .appleMusic {
					self.syncMusic()
				} else if type == .began {
					self.pause()
				}
			}
		}
		installLocalCommands()
	}

	private func setSource(_ newSource: LibrarySource)
	{
		guard source != newSource else {
			return
		}
		systemVolume.cancel()
		source = newSource
		guard interruptionObserver != nil else {
			return
		}
		// MusicKit owns its own system transport and Now Playing metadata.
		for (command, target) in remoteTargets {
			command.removeTarget(target)
		}
		remoteTargets.removeAll()
		if newSource == .local {
			installLocalCommands()
		}
	}

	private func installLocalCommands()
	{
		let center = MPRemoteCommandCenter.shared()
		addRemote(center.playCommand) { model, _ in
			if !model.is_playing {
				model.play_pause()
			}
		}
		addRemote(center.pauseCommand) { model, _ in model.pause() }
		addRemote(center.nextTrackCommand) { model, _ in
			model.next_song()
		}
		addRemote(center.previousTrackCommand) { model, _ in
			model.previous_song()
		}
		addRemote(center.changePlaybackPositionCommand) { model, time in
			if let time {
				model.seek(to: time)
			}
		}
	}

	private func addRemote(
		_ command: MPRemoteCommand,
		action:
			@escaping @MainActor (
				MusicPlayerViewModel, TimeInterval?
			) -> Void
	)
	{
		let target = command.addTarget { @Sendable [weak self] event in
			let position =
				(event as? MPChangePlaybackPositionCommandEvent)?
				.positionTime
			Task { @MainActor in
				guard let self, self.source == .local else {
					return
				}
				action(self, position)
			}
			return .success
		}
		remoteTargets.append((command, target))
	}

	private func publishNowPlaying()
	{
		guard interruptionObserver != nil, source == .local,
			let song = current_song, player != nil
		else {
			return
		}
		var info: [String: Any] = [
			MPMediaItemPropertyTitle: song.name,
			MPMediaItemPropertyArtist: song.artist,
			MPMediaItemPropertyAlbumTitle: song.album,
			MPNowPlayingInfoPropertyElapsedPlaybackTime:
				current_time,
			MPMediaItemPropertyPlaybackDuration: duration,
			MPNowPlayingInfoPropertyPlaybackRate: is_playing
				? 1.0 : 0.0
		]
		if let image = song.artwork {
			// MediaPlayer requests this synchronously on its private access queue.
			// Capture the immutable image only, without inheriting MainActor.
			info[MPMediaItemPropertyArtwork] = MPMediaItemArtwork(
				boundsSize: image.size
			) { @Sendable _ in image }
		}
		MPNowPlayingInfoCenter.default().nowPlayingInfo = info
	}
}
