import Foundation
import MusicKit
import Photos

extension ReviewRegression {
  @MainActor
  static func test_release_behaviors() async {
    let photos = TestPhotos()
    let output = TestOutputVolume()
    let apple = TestMusicService()
    let vm = MusicPlayerViewModel(load_library: false, service: apple, systemVolume: output, photos: photos)
    let list = Array(songs().prefix(3))
    let oldURL = URL(fileURLWithPath: "/local-view.png")
    let movie = URL(fileURLWithPath: "/photo-video.mov")
    let image = URL(fileURLWithPath: "/photo-item.heic")
    vm.install(LibrarySnapshot(songs: list, pictures: [oldURL]), source: .local)
    expect(photos.requests == 0 && photos.reads == 0, "no Photos access from music")
    photos.status = .restricted
    vm.checkPhotoAccess()
    expect(vm.photoAccess == .restricted && photos.reads == 0, "reflect access before opening Photos")
    photos.status = .notDetermined
    vm.openPhotos()
    await vm.waitForPhotos()
    expect(photos.requests == 1 && photos.reads == 0 && vm.photoAccess == .denied,
           "deny does not enumerate Photos")
    vm.openPhotos()
    await vm.waitForPhotos()
    expect(photos.requests == 1 && vm.pictures == [.file(oldURL)], "no repeat prompt or local loss")
    photos.index.append(.file(image), type: .image)
    photos.index.append(.file(movie), type: .video)
    photos.index.append(.file(movie), type: .audio)
    photos.status = .limited
    vm.checkPhotoAccess()
    await vm.waitForPhotos()
    expect(vm.pictures == [.file(oldURL), .file(image)] && vm.videos == [.file(movie)] &&
           vm.photoAccess == .limited, "limited library splits images and movies, ignores audio")
    let initialReads = photos.reads
    vm.openPhotos()
    await vm.waitForPhotos()
    expect(photos.reads == initialReads, "photos and videos share the live index")
    vm.openPhotos(forceRefresh: true)
    await vm.waitForPhotos()
    expect(photos.reads == initialReads + 1, "explicit refresh always rechecks the library")
    let classic = MenuCase(defaults: nil)
    for key in [WheelInput.rotate(2), .center, .rotate(1), .center] { classic.handle(key, player: vm) }
    let nano = NanoState()
    nano.open(.app(.photos))
    nano.showPhoto(1, count: vm.pictures.count)
    var previous = vm.pictures
    photos.index.images.insert(.file(URL(fileURLWithPath: "/new.jpg")), at: 0)
    photos.changed?()
    await vm.waitForPhotos()
    classic.mediaChanged(vm, previous: previous, page: .picture)
    nano.photosChanged(from: previous, to: vm.pictures)
    expect(nano.photo == 2 && classic.selected_index == 2 && classic.page.photoOpen, "viewers follow selected asset after inserts")
    previous = vm.pictures
    photos.index.images.removeLast()
    photos.index.videos = []
    photos.changed?()
    await vm.waitForPhotos()
    classic.mediaChanged(vm, previous: previous, page: .picture)
    nano.photosChanged(from: previous, to: vm.pictures)
    expect(nano.current == .app(.photos) && !classic.page.photoOpen, "deleted or revoked photos close both viewers")
    expect(vm.videos.isEmpty && vm.pictures.count == 2, "Photos change invalidates video results")
    photos.status = .authorized
    photos.index.images = []
    photos.index.videos = [.file(movie)]
    vm.openPhotos()
    await vm.waitForPhotos()
    expect(vm.videos.count == 1 && vm.pictures.count == 1, "full access reindexes")
    photos.status = .restricted
    vm.checkPhotoAccess()
    await vm.waitForPhotos()
    expect(vm.pictures == [.file(oldURL)] && vm.videos.isEmpty && photos.changed == nil, "revoke removes only system items")
    photos.status = .notDetermined
    photos.response = .authorized
    photos.delay = .milliseconds(30)
    vm.openPhotos()
    vm.openPhotos()
    await vm.waitForPhotos()
    expect(photos.requests == 2 && vm.videos.count == 1, "simultaneous first visits make one request")
    photos.index.images = [.file(image)]
    photos.changed?()
    await Task.yield()
    photos.status = .denied
    vm.checkPhotoAccess()
    expect(vm.videos.isEmpty && !vm.loadingPhotos, "in-flight index is dropped immediately on revocation")
    await vm.waitForPhotos()
    expect(vm.pictures == [.file(oldURL)] && vm.videos.isEmpty && !vm.loadingPhotos, "revoked in flight")
    vm.adjustVolume(by: -0.1)
    let local = vm.current_volume
    expect(abs(local - 0.7) < 0.001 && output.updates.isEmpty, "local volume never touches output")

    let saved = TrackGroup(id: "saved", name: "Custom", indices: [0, 2, 0])
    apple.authorization = .authorized
    apple.response = LibrarySnapshot(songs: [list[2], list[0], list[1]], playlists: [saved])
    vm.load(.appleMusic)
    await vm.waitForLibrary()
    expect(vm.classicTracks.indices == [1, 2, 0] && vm.playlists == [saved] && vm.allTracks.indices == [0, 1, 2],
           "title view leaves original indices and playlist order intact")
    let titles = ["Song 20", "song 2", " Alpha ", "Alpha", "Beta"]
    let mixed = titles.enumerated().map { Song(name: $1, artist: $0 == 2 ? "Z" : "A", file_name: "\($0)", duration: 2) }
    expect(TrackGroup.byTitle(mixed).indices == [3, 2, 4, 1, 0], "natural title, artist and numeric ordering")
    let menu = MenuCase(defaults: nil)
    func send(_ command: WheelInput) { menu.handle(command, player: vm) }
    send(.rotate(3)); send(.center)
    expect(menu.menu_state == .shuffleSongs && menu.title == "随机播放" && menu.shuffle_items == ["开启", "关闭"],
           "Shuffle Songs opens a separate two-row menu")
    expect(menu.selected_index == 1 && !vm.shuffleEnabled && !vm.hasSelection, "entering highlights Off without playback")
    send(.rotate(-5))
    expect(menu.selected_index == 0 && !vm.shuffleEnabled, "browsing On does not apply it")
    send(.menu)
    expect(menu.menu_state == .root && menu.selected_index == 3 && !vm.shuffleEnabled, "MENU restores Shuffle Songs without changes")
    send(.center); send(.rotate(-1)); send(.center)
    expect(menu.menu_state == .shuffleSongs && vm.shuffleEnabled && !vm.is_playing && !vm.hasSelection,
           "confirming On stays in the submenu without choosing a song")
    send(.menu); send(.center)
    expect(menu.selected_index == 0 && vm.shuffleEnabled, "reopening highlights the confirmed mode")
    send(.rotate(5)); send(.center)
    expect(menu.selected_index == 1 && !vm.shuffleEnabled, "second row confirms Off")
    send(.menu); send(.rotate(-3))
    send(.center); send(.rotate(1)); send(.center); send(.rotate(1)); send(.center)
    await vm.waitForPlayback()
    expect(apple.prepared == ["First","Second","Third"] && vm.current_song_index == 2 && vm.queue.cursor == 1,
           "the displayed title and the active queue agree")
    send(.rotate(1))
    expect(abs((output.level ?? 0) - 0.5) < 0.001 && vm.current_volume == local, "Classic wheel uses physical output")
    vm.seek(to: 1)
    apple.state = MusicSnapshot(position: nil, time: 0, playing: true)
    vm.syncMusic()
    expect(vm.current_time == 1, "transiently missing identity cannot update just the clock")
    apple.state = MusicSnapshot(position: 0, time: .nan, playing: true)
    apple.playbackChanged?()
    expect(vm.current_song?.name == "First" && vm.current_time == 0, "new item with pending time drops the old clock")
    apple.state = MusicSnapshot(position: 2, time: 0.12, playing: true)
    apple.playbackChanged?()
    expect(vm.current_song?.name == "Third" && vm.current_time == 0.12 && vm.queue.cursor == 2,
           "immediate automatic MusicKit change without a timer tick")
    send(.menu)
    expect(menu.selected_index == 1, "sorted list keeps chosen row after auto advance")
    send(.menu); send(.menu); send(.rotate(3))
    vm.pause()
    let retained = vm.queue
    send(.center); send(.rotate(-1))
    expect(!apple.shuffle && vm.queue == retained && vm.current_time == 0.12, "preview leaves MusicKit unchanged")
    send(.center)
    expect(vm.queue == retained && !vm.is_playing && vm.current_time == 0.12 && apple.shuffle,
           "shuffle on preserves queue, position and pause")
    send(.rotate(1)); send(.center)
    expect(!vm.shuffleEnabled && !apple.shuffle && !vm.is_playing && vm.queue == retained,
           "shuffle off leaves the same paused song")
    vm.shuffleSetting = .albums
    expect(apple.albumOrder == [2, 0, 1] && !apple.shuffle, "album shuffle preserves disc order in MusicKit")
    send(.menu); send(.center)
    expect(menu.selected_index == 0, "an active album shuffle also opens on On")
    send(.center)
    expect(vm.shuffleSetting == .albums && apple.albumOrder == [2, 0, 1], "confirming On preserves album shuffle")
    send(.rotate(1)); send(.center); send(.menu)
    expect(apple.albumOrder == nil && vm.shuffleSetting == .off && menu.selected_index == 3,
           "confirming Off restores queue and MENU restores the root cursor")
    let prefs = AppPreferences(defaults: nil)
    prefs.sounds = false
    let shuffle = ShuffleController(output: OutputProbe())
    shuffle.attach(vm, settings: prefs)
    shuffle.down(.plus); shuffle.up(.plus)
    expect(abs((output.level ?? 0) - 0.55) < 0.001 && vm.current_volume == local, "Shuffle + with Apple Music")
    shuffle.down(.minus)
    try? await Task.sleep(for: .milliseconds(710))
    shuffle.up(.minus)
    expect((output.level ?? 1) < 0.50 && !vm.is_playing, "Shuffle sustained volume actually reaches output")
    shuffle.detach()
    output.level = 0.98
    expect(!vm.adjustVolume(by: 0.05) && output.level == 1, "system gain ceiling")
    output.level = nil
    let count = output.updates.count
    expect(!vm.adjustVolume(by: -0.05) && count == output.updates.count, "fixed route reports no fake gain")
    vm.install(LibrarySnapshot(songs: list), source: .local)
    apple.state = MusicSnapshot(position: 2, time: 1, playing: true)
    apple.playbackChanged?()
    expect(vm.current_song_index == 0 && !vm.is_playing && vm.current_volume == local, "no stale MusicKit event")
    #if targetEnvironment(macCatalyst)
    let channelGains = DeviceOutputVolume.balancedLevels([0.8, 0.4], target: 0.6)
    expect(abs(channelGains[1] - 0.3) < 0.001, "Mac volume preserves speaker balance")
    #endif

    let items = LibraryFixtures.tracks()
    let entries = items.map { MusicPlayer.Queue.Entry($0) }
    let index = MusicQueueIndex(items: items, entries: entries)
    expect(index.resolve(entryID: entries[1].id, songID: nil, name: "", artist: nil, liveIndex: nil) == 1,
           "queue entry can be mapped before item hydration")
    expect(index.resolve(entryID: "new", songID: "catalog123", name: "Two", artist: "Guest", liveIndex: nil) == 1,
           "catalog ID replacing library ID can be resolved")
    expect(index.resolve(entryID: "new", songID: nil, name: "", artist: nil, liveIndex: 3) == 3,
           "live queue offset handles redacted metadata")
    expect(index.resolve(entryID: entries[0].id, songID: "catalog123", name: "Two", artist: "Guest", liveIndex: nil) == 1,
           "reused entry IDs cannot pin an old title during a catalog transition")
    expect(index.resolve(entryID: entries[0].id, songID: "A2", name: "", artist: nil, liveIndex: nil) == 1,
           "updated item ID overrides stale entry binding without a title")
    let copies = [items[0], items[1], items[0]]
    let duplicate = MusicQueueIndex(items: copies, entries: copies.map { MusicPlayer.Queue.Entry($0) })
    expect(duplicate.resolve(entryID: "fresh", songID: "A3", name: "Three", artist: "Robin", liveIndex: 2) == 2,
           "duplicate playlist occurrence mapped to actual queue position")
    expect(duplicate.resolve(entryID: "fresh", songID: "A3", name: "Three", artist: "Robin", liveIndex: nil) == nil,
           "duplicate song is never guessed by title")
    for (text, expected) in [
      ("感情グラス，Botan Kamiina", ["ja","en"]),
      ("感情グラス，Botan Kamiina(CV.テスト)", ["ja","en","ja"]),
      ("おはよう，World！中文", ["ja","en","zh"]),
      ("Hello (Live) 2026", ["en"]),
      ("你好, hello / привет мир", ["zh","en","ru"]),
      ("春天 Hello 世界", ["zh","en","zh"]),
      ("Summer 夜の歌 feat. 민지", ["en","ja","en","ko"]),
      ("東京タワー 2026，海边", ["ja","zh"]),
      ("你好 こんにちは Hello 안녕", ["zh","ja","en","ko"])
    ] {
      let runs = SpeechRun.split(text)
      print("VOICE:", text, runs.map(\.language))
      expect(runs.map(\.text).joined() == text, "multilingual speech preserves characters and punctuation")
      expect(runs.map { String($0.language.prefix(2)) } == expected, "mixed-language track \(text)")
    }
    expect(SpeechRun.split("你好").first?.language == "zh-CN", "shared Han glyphs use the default Mandarin voice")
    expect(SpeechRun.split("").isEmpty, "no utterance for a silent mode change")
    let legacy = UserDefaults(suiteName: "legacy-\(UUID())")!
    legacy.set("iPod nano 6", forKey: "app.device")
    expect(AppPreferences(defaults: legacy).device == .nano && DeviceStyle.nano.rawValue == "iPod Nano",
           "device title changes without discarding saved settings")
    legacy.removeObject(forKey: "app.device")
  }
}
