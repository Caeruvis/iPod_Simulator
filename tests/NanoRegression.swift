import Foundation
import UIKit
import SwiftUI

@MainActor final class TestCounter: StepCounter {
  var permission: FitnessLog.Access = .idle
  var counts: [Int?] = []
  var readCount = 0
  var listener: ResultHandler?
  func read(from start: Date, to end: Date, completion: @escaping ResultHandler) {
    readCount += 1
    completion(counts.isEmpty ? nil : counts.removeFirst())
  }
  func updates(from start: Date, completion: @escaping ResultHandler) { listener = completion }
  func stop() { listener = nil }
}

extension ReviewRegression {
  private static func testNanoGeometry() {
    typealias Layout = NanoGeometry
    let body = CGRect(origin: .zero, size: Layout.body)
    let glass = Layout.glass
    let screen = CGRect(x: Layout.screenCenter.x - Layout.screenSide / 2,
                        y: Layout.screenCenter.y - Layout.screenSide / 2,
                        width: Layout.screenSide, height: Layout.screenSide)
    // The printed front view is 0.07 mm taller than the nominal 37.5 mm at a width of 40.9 mm.
    expect(abs(body.height / body.width - 97.701 / 106.358) < 0.00001, "matches the measured front elevation")
    expect(abs(body.height * 40.9 / body.width - 37.5) < 0.1, "within a tenth of a millimeter of the physical case")
    expect(abs(glass.width / body.width - 0.894) < 0.001 && body.contains(glass), "inset rounded glass")
    expect(abs(screen.width / body.width - 0.712) < 0.001 && glass.contains(screen), "guide's square display")
    expect(abs(screen.midX - body.midX) < 0.5 && abs(screen.midY - body.midY) < 0.5, "centered LCD")
    let keys = Layout.Key.allCases
    for (key, center) in zip(keys, [0.066, 0.284, 0.871]) {
      let cap = key.cap
      let target = key.target
      expect(abs(cap.midX / body.width - center) < 0.001 && cap.maxY == 0, "cap on its measured centerline")
      expect(abs(cap.width / body.width - (key == .home ? 0.215 : 0.089)) < 0.001 && cap.height < 3.1,
             "shallow cap, wider on the right")
      expect(target.width >= 44 && target.height >= 44 && target.contains(cap), "control covers the thin cap")
      expect(keys.filter { $0 != key }.allSatisfy { !$0.target.intersects(target) }, "independent targets")
    }
  }

  @MainActor private static func testNanoMotion(_ nano: NanoState, store: UserDefaults) {
    expect(!nano.smallIcons && nano.icons[nano.page] == .music, "center music in the large icon strip")
    expect(nano.pageCount == 10 && nano.icons.prefix(3) == [.playing, .music, .radio], "firmware 1.2 ordering")
    nano.page = nano.icons.firstIndex(of: .settings)!
    nano.open(.app(.settings))
    nano.open(.general)
    nano.open(.homeSettings)
    nano.toggleIconSize()
    nano.home()
    expect(nano.smallIcons && nano.page == 2 && nano.pageCount == 3, "small icons keep Settings in view")
    let pages = stride(from: 0, to: nano.icons.count, by: nano.perPage).map {
      Array(nano.icons.dropFirst($0).prefix(nano.perPage))
    }
    expect(pages.map(\.count) == [4, 4, 2], "10 apps across three pages")
    expect(Set(pages.flatMap { $0 }) == Set(NanoApp.allCases), "all apps reachable exactly once")
    for (page, apps) in pages.enumerated() {
      nano.page = page
      for app in apps {
        nano.open(.app(app))
        expect(nano.current == .app(app), "app opens")
        nano.back()
        expect(nano.page == page && nano.current == nil, "home returns to original page")
      }
    }
    nano.moveIcon(.photos, to: 0)
    expect(nano.icons.first != .photos, "outside editing, a swipe cannot reorder icons")
    nano.toggleEditing()
    nano.moveIcon(.photos, to: 0)
    nano.moveIcon(.fitness, to: 100)
    nano.home()
    let restored = NanoState(defaults: store)
    expect(restored.icons.first == .photos && restored.icons.last == .fitness, "icon order survives restart")
    expect(restored.smallIcons && !nano.editing && nano.page == 2, "size and page on commit")
    store.set(["照片", "照片", "旧功能"], forKey: "nano.iconOrder")
    let migrated = NanoState(defaults: store)
    expect(migrated.icons.count == NanoApp.allCases.count && Set(migrated.icons) == Set(NanoApp.allCases),
           "invalid or obsolete launchers cannot duplicate or lose apps")

    func move(_ x: CGFloat, _ y: CGFloat = 0, _ index: Int = 0, home: Bool = false) -> NanoSwipe {
      NanoSwipe.track(CGSize(width: x, height: y), index: index, count: 3, width: 288, canGoBack: !home)
    }
    expect(move(120, 160).target == .idle, "vertical scroll does not become a page gesture")
    expect(move(6).change(predicted: 300, width: 288) == 0, "tap jitter never dismisses an app")
    expect(move(70).change(predicted: 80, width: 288) == 0, "short pull restores the same screen")
    expect(move(50).change(predicted: 230, width: 288) == -1, "fast horizontal flick")
    expect(move(560).offset == 288 && move(100).target == .back, "back reveals stationary parent")
    for x: CGFloat in [110, 156, 178, 208, 288] {
      let swipe = move(x)
      expect(swipe.offset + swipe.remainingSlide(width: 288) == 288, "back settles exactly at the screen edge")
    }
    expect(move(140, 0, 1).remainingSlide(width: 288) == 288, "panel drags do not shorten a later dismissal")
    expect(move(140, 0, 1).target == .pages, "page two goes back to page one before leaving the app")
    expect(move(-130).change(predicted: -150, width: 288) == 1, "swipe forward")
    expect(move(150, home: true).offset < 50 && move(-200, 0, 2).offset > -55, "resist overdrag at both boundaries")
    nano.open(.app(.playing))
    nano.selectPanel(2, photoCount: 0, lyrics: false)
    expect(nano.controls == 0, "empty lyrics never lead to a blank page")
    nano.selectPanel(2, photoCount: 0, lyrics: true)
    expect(nano.controls == 2, "lyrics use a third page")
    nano.home()
    nano.open(.app(.playing))
    expect(nano.controls == 0 && nano.showControls, "reopening starts on transport")
    nano.home()

    func fraction(_ x: CGFloat, _ previousX: CGFloat?, _ rise: CGFloat) -> Double {
      NanoScrub.fraction(x: x, previousX: previousX, previous: 0.5, rise: rise, width: 200)
    }
    expect(fraction(220, nil, 0) == 1 && fraction(-12, nil, 0) == 0, "clamped scrubber")
    expect(fraction(150, 100, 0) == 0.75 && fraction(150, 100, 150) == 0.525, "upward movement increases precision")
    expect(NanoSection.position(at: -1, count: 4) == 0 && NanoSection.position(at: 1.1, count: 4) == 3
           && NanoSection.position(at: 0, count: 0) == nil, "index drag clamps both ends and survives empty library")
  }

  @MainActor static func test_nano_and_preferences() async {
    testNanoGeometry()
    let suite = "local.ipod.regression." + UUID().uuidString
    let store = UserDefaults(suiteName: suite)!
    defer { store.removePersistentDomain(forName: suite) }
    let vm = MusicPlayerViewModel(load_library: false, defaults: store)
    let settings = AppPreferences(defaults: store)
    let classic = MenuCase(defaults: store)
    let shuffle = ShuffleController(output: OutputProbe())
    let nano = NanoState(defaults: store)
    testNanoMotion(nano, store: store)
    nano.open(.app(.photos))
    nano.showPhoto(0, count: 0)
    expect(nano.current == .app(.photos), "empty photos cannot select invalid index")
    nano.showPhoto(14, count: 18)
    nano.photo = 15
    nano.back()
    expect(nano.current == .app(.photos) && nano.photo == 15, "retain swiped photo on return")
    nano.home()
    nano.open(.app(.clock))
    let now = Date()
    let midnight = Date(timeIntervalSince1970: 0)
    expect(WorldClock.display(midnight, in: TimeZone(identifier: "Asia/Shanghai")!) == "01 日  08:00",
           "Beijing time independent of device time zone")
    expect(WorldClock.display(midnight, in: TimeZone(identifier: "America/New_York")!) == "31 日  19:00",
           "world clock crosses date boundary")
    nano.stopwatch.toggle(at: now)
    nano.countdown.toggle(at: now)
    nano.home()
    nano.open(.app(.music))
    expect(nano.stopwatch.seconds(at: now + 15) == 15, "stopwatch across page changes")
    expect(nano.countdown.seconds(at: now + 15) == 45, "timer across pages")
    nano.stopwatch.mark(at: now + 14)
    nano.stopwatch.mark(at: now + 17)
    expect(nano.stopwatch.lap(0) == 14 && nano.stopwatch.lap(1) == 3, "stopwatch separates lap and total")
    nano.stopwatch.toggle(at: now + 20)
    nano.stopwatch.mark(at: now + 32)
    expect(nano.stopwatch.splits.count == 2 && nano.stopwatch.lap(2) == 0, "paused watches cannot add laps")
    var resumed = nano.stopwatch
    resumed.toggle(at: now + 40)
    resumed.mark(at: now + 42)
    expect(resumed.lap(2) == 5, "lap excludes time spent paused")
    nano.countdown.toggle(at: now + 20)
    expect(nano.stopwatch.seconds(at: now + 40) == 20, "stopwatch pause")
    expect(nano.countdown.seconds(at: now + 50) == 40, "countdown pause")
    nano.countdown.set(1); nano.toggleTimer()
    try? await Task.sleep(for: .milliseconds(1150))
    expect(nano.alarm && nano.countdown.seconds(at: .now) == 0, "alarm actually fires")
    nano.resetTimer()
    expect(!nano.alarm && nano.countdown.remaining == 1, "alarm resets")
    let empty = TrackGroup(id: "a", name: "A", indices: [])
    nano.mix(empty, player: vm)
    expect(vm.current_song == nil && nano.current == .app(.music), "empty Genius cannot invent tracks")
    vm.songs = [Song(name: "Corrupt", artist: "", file_name: "broken.mp3", duration: 0)]
    nano.mix(vm.allTracks, player: vm)
    expect(!vm.is_playing && nano.current == .app(.music), "Genius ignores undecodable sources")
    var input = Array(songs().prefix(3))
    input[1].kind = .podcast
    input[2].genre = "Folk"
    input[2].composer = "Alex"
    vm.songs = input
    let music = NanoState.music(in: vm)
    expect(music.indices == vm.classicTracks.indices.filter { $0 != 1 }, "only songs in the title-sorted nano queue")
    let labels = [" A", "A", "B", "歌曲", "2"].map { Song(name: $0, artist: "", file_name: $0, duration: 1) }
    let sections = NanoSection.index(.all(labels), in: labels)
    expect(sections.map(\.row) == [0, 2, 3, 4] && sections.map(\.label) == ["A", "B", "G", "#"],
           "alphabet rail groups trimmed and multilingual titles by first occurrence")
    nano.prepareMixes(.artists, player: vm)
    expect(!nano.mixes.isEmpty && nano.mixes.allSatisfy { group in
      group.indices.contains { vm.songs[$0].canMix }
    }, "the carousel only pages through playable mixes")
    nano.mixPage = 99
    nano.prepareMixes(.albums, player: vm)
    expect(nano.mixPage == 0 && nano.geniusCategory == .albums, "changing mix categories resets paging")
    nano.mix(.all(vm.songs), player: vm)
    expect(Set(vm.queue.group.indices) == [0, 2] && vm.is_playing, "mix contains actual songs only")
    expect(vm.groups(.genres).first { $0.name == "Folk" }?.indices == [2], "genre grouping")
    expect(vm.groups(.composers).first { $0.name == "Alex" }?.indices == [2], "composer grouping")
    expect(vm.groups(.podcasts).first?.indices == [1], "podcast episodes")
    let real = vm.player
    classic.navigate(to: .now_playing)
    classic.handle(.center, player: vm)
    expect(classic.layer == .seek, "control layer held by Classic")
    let group = vm.queue.group
    settings.device = .shuffle
    settings.sounds = false
    settings.voiceOver = false
    settings.haptics = false
    shuffle.attach(vm, settings: settings)
    expect(shuffle.mode == .repeatAll && vm.player === real && vm.queue.group == group,
           "enter powered Shuffle without changing audio")
    shuffle.detach()
    settings.device = .nano
    expect(nano.current == .app(.playing) && classic.layer == .seek && vm.player === real, "device states independent")
    vm.setLimit(0.6)
    vm.setVolume(0.21)
    vm.rate(3)
    let index = vm.current_song_index
    vm.savePlaylist(name: "Preserved", indices: [0, 2])
    vm.playback_mode = .repeat_one
    settings.finish = .ocean
    settings.appearance = .dark
    classic.extended = true
    classic.equalizer = 2
    classic.backlight = 75
    let stored = AppPreferences(defaults: store)
    let storedMenu = MenuCase(defaults: store)
    let restored = MusicPlayerViewModel(load_library: false, defaults: store)
    restored.install(LibrarySnapshot(songs: input), source: .local)
    restored.play_song(at: index)
    restored.pause()
    expect(stored.device == .nano && stored.finish == .ocean && stored.appearance == .dark, "appearance persistence")
    expect(!stored.haptics && !stored.sounds && !stored.voiceOver, "feedback persistence")
    expect(storedMenu.backlight == 75 && storedMenu.equalizer == 2 && storedMenu.extended, "Classic settings persistence")
    expect(restored.currentRating == 3 && restored.repeatMode == .one, "ratings and repeat persist")
    expect(restored.volumeLimit == 0.6 && abs(restored.current_volume - 0.21) < 0.01, "volume restored below cap")
    expect(restored.playlists.first?.indices == [0, 2], "list restored by stable IDs")
    let tuner = RadioTuner(defaults: store)
    tuner.tune(0)
    expect(tuner.frequency == 875, "FM lower bound")
    tuner.tune(1200)
    expect(tuner.frequency == 1080, "FM upper bound")
    tuner.favorite()
    let radio = RadioTuner(defaults: store)
    expect(radio.favorites == [1080] && radio.frequency == 1080, "FM presets persist")
    radio.toggle(player: vm)
    expect(radio.playing && !vm.is_playing, "simulated FM audio is exclusive")
    let clockStart = radio.timeline!.start
    radio.togglePause(player: vm, at: clockStart + 5)
    expect(!radio.playing && radio.timeline?.position(at: clockStart + 12) == 5, "pause keeps the FM position")
    radio.seek(3, at: clockStart + 12)
    radio.togglePause(player: vm, at: clockStart + 14)
    expect(radio.playing && radio.timeline?.position(at: clockStart + 16) == 5, "FM resumes from the thumb")
    radio.tune(970)
    expect(radio.timeline?.pausedAt == nil && radio.frequency == 970, "tuning clears delayed audio")
    radio.stop()
    expect(!radio.playing && radio.timeline == nil, "radio stops and releases the loop")
    var fm = RadioTimeline(start: now)
    fm.pause(at: now + 3)
    expect(fm.position(at: now + 990) == 90, "FM pause history is bounded to 15 minutes")
    fm.resume(at: now + 990)
    fm.seek(-30, at: now + 995)
    expect(fm.position(at: now + 995) == 95, "FM seek clamps the oldest instant")
    fm.seek(2000, at: now + 998)
    expect(fm.position(at: now + 998) == 998, "FM seek clamps the live edge")
    let device = FitnessLog(defaults: nil)
    device.refresh()
    expect(device.access == .unavailable, "no fabricated readings on a simulator or Catalyst")
    let sensor = TestCounter()
    let log = FitnessLog(defaults: store, sensor: sensor)
    log.refresh()
    expect(log.access == .idle && sensor.readCount == 0, "opening fitness never requests permission")
    sensor.permission = .denied
    log.refresh(request: true)
    expect(log.access == .denied && sensor.readCount == 0, "denied motion permission blocks the read")
    sensor.permission = .idle
    sensor.counts = [1000]
    log.refresh(request: true)
    expect(log.access == .ready && log.steps == 1000, "explicit grant reads today's steps")
    sensor.permission = .ready
    log.toggle(at: now)
    let oldListener = sensor.listener
    sensor.listener?(1123)
    log.toggle(at: now + 1800)
    log.stopUpdates()
    oldListener?(2345)
    expect(log.steps == 1123 && sensor.listener == nil, "stale updates do not change a hidden page")
    let midnightWalk = FitnessLog(defaults: nil, sensor: sensor)
    let day = Calendar.current.startOfDay(for: now)
    sensor.counts = [700, 52, 31]
    midnightWalk.refresh(now: day - 1200)
    midnightWalk.toggle(at: day - 1200)
    midnightWalk.stopUpdates()
    midnightWalk.refresh(now: day + 1200)
    expect(midnightWalk.steps == 31 && midnightWalk.current(at: day + 1200)?.steps == 83,
           "midnight walk includes prior steps without inflating today's total")
    midnightWalk.refresh()
    expect(midnightWalk.access == .failed, "sensor failure allows retry")
    let reload = FitnessLog(defaults: store)
    expect(reload.records.first?.steps == 123 && reload.records.first?.duration == 1800, "walk history")
    expect(abs((reload.records.first?.kilocalories ?? 0) - 114) < 0.01, "time/weight walking estimate")
    let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    try! FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: folder) }
    let fixture = (Bundle.main.resourceURL ?? Bundle.main.bundleURL).appending(path: "memo.m4a")
    try! FileManager.default.copyItem(at: fixture, to: folder.appending(path: "test.m4a"))
    let memos = VoiceMemos(folder: folder, authorize: { false })
    expect(memos.files.count == 1, "memo list")
    memos.record(music: vm)
    try? await Task.sleep(for: .milliseconds(40))
    expect(!memos.recording && !memos.asking && memos.error != nil, "microphone denied")
    let memo = memos.files[0]
    memos.play(memo, music: vm)
    expect(memos.playing == memo.url, "memo plays")
    memos.stop()
    expect(memos.playing == nil, "memo stops")
    memos.delete(memo)
    expect(memos.files.isEmpty && !FileManager.default.fileExists(atPath: memo.url.path), "memo removal in temp directory")
    let late = VoiceMemos(folder: folder, authorize: {
      try? await Task.sleep(for: .milliseconds(60))
      return true
    })
    late.record(music: vm)
    late.stop()
    try? await Task.sleep(for: .milliseconds(130))
    expect(late.files.isEmpty && !late.recording, "dismissal cancels delayed permission")
    expect(BatteryPalette(level: -1, low_power: false).base == .gray, "unknown is not low battery")
    vm.songs = []
  }
}
