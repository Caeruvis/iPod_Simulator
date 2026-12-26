import AVFoundation
import Foundation

extension ReviewRegression {
  @MainActor static func test_transitions() async {
    let input = Array(songs().prefix(3))
    let mock = TestMusicService()
    let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    try! FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: root) }
    let fixture = Bundle.main.url(forResource: "first", withExtension: "mp3")!
    try! FileManager.default.copyItem(at: fixture, to: root.appending(path: "valid.mp3"))
    let media = LocalMedia(bundle: root, documents: root.appending(path: "data"))
    let vm = MusicPlayerViewModel(load_library: false, media: media, service: mock)

    vm.load_songs()
    expect(vm.libraryState == .loading, "scan starts immediately")
    vm.load(.appleMusic, requestAccess: true)
    await vm.waitForLibrary()
    expect(vm.authorization == .denied && vm.libraryState == .ready && vm.songs.count == 1,
           "denied authorization during local scan does not cancel it")
    expect(vm.source == .local && mock.reads == 0, "no library read when denied")
    let menu = MenuCase(defaults: nil)
    for state in [MenuState.video, .picture] {
      menu.navigate(to: state)
      for event in [WheelInput.rotate(1), .rotate(-1), .center] { menu.handle(event, player: vm) }
      expect(menu.selected_index == 0 && menu.menu_state == state, "empty grid with one real song")
      menu.handle(.menu, player: vm)
      expect(menu.menu_state == .root, "MENU exits zero-photo or zero-video grid")
    }

    var distinct = input
    distinct[0].albumArtist = "Robin"
    distinct[1].albumArtist = "Lee"
    vm.songs = distinct
    expect(vm.albums.count == 3 && Set(vm.albums.map(\.artist)) == ["Robin", "Lee", "Alice"],
           "the album artist disambiguates equal names without artwork")
    expect(vm.artworkIndices.isEmpty && vm.allTracks.indices == [0, 1, 2], "library caches rebuilt")

    vm.songs = input
    vm.play_song(at: 1)
    vm.pause()
    vm.seek(to: 6)
    let paused = vm.player
    let shuffle = ShuffleController(output: OutputProbe())
    let prefs = AppPreferences(defaults: nil)
    prefs.haptics = false
    shuffle.attach(vm, settings: prefs)
    expect(shuffle.mode == .repeatAll && vm.player === paused && vm.current_time == 6 && !vm.is_playing,
           "fresh Shuffle adopts paused Classic selection")
    shuffle.switchTo(.off)
    shuffle.detach()
    shuffle.attach(vm, settings: prefs)
    expect(shuffle.mode == .off && !shuffle.battery.is_active, "explicit power off survives re-entry")
    shuffle.detach()
    vm.songs = [input[0]]
    expect(vm.player == nil && vm.timer == nil && vm.queue.index == 0 && !vm.is_playing,
           "changing a nonempty library invalidates the old player")

    vm.songs = input
    vm.repeatMode = .off
    vm.play_song(at: 0)
    vm.seek(to: vm.duration - 0.45)
    for _ in 0..<50 where vm.current_song_index == 0 {
      try? await Task.sleep(for: .milliseconds(50))
    }
    expect(vm.current_song_index == 1 && vm.is_playing && vm.player?.isPlaying == true,
           "actual AVAudioPlayer completion advances once")
    vm.play_song(at: 2)
    vm.seek(to: vm.duration - 0.45)
    for _ in 0..<50 where vm.is_playing {
      try? await Task.sleep(for: .milliseconds(50))
    }
    expect(vm.current_song_index == 2 && vm.current_time == vm.duration && !vm.is_playing && vm.timer == nil,
           "last song naturally stops with repeat off")
    vm.play_pause()
    expect(vm.current_time < 1 && vm.is_playing, "play from a finished queue restarts the last song")
    vm.stepTime(1000, withinTrack: true)
    expect(!vm.is_playing && vm.current_song_index == 2 && vm.current_time >= vm.duration - 0.3,
           "hold at boundary will not skip")
    vm.seek(to: 4)
    let stable = vm.player
    expect(!vm.play(TrackGroup(id: "bad", name: "bad", indices: [1, 99])), "stale group rejected")
    expect(vm.player === stable && vm.current_time == 4 && !vm.is_playing, "stale group has no side effects")

    var invalid = input
    invalid[1] = Song(name: "Bad", artist: "Tester", file_name: "broken.mp3", duration: 0)
    vm.songs = invalid
    vm.play_song(at: 0)
    vm.pause()
    vm.seek(to: 5)
    vm.next_song()
    expect(vm.current_song_index == 0 && !vm.is_playing && vm.current_time == 5 && vm.playbackError != nil,
           "corrupt next preserves paused A")
    vm.play_pause()
    expect(vm.is_playing && vm.playbackError == nil, "resume A clears stale playback error")
    vm.seek(to: vm.duration - 0.45)
    for _ in 0..<50 where vm.is_playing {
      try? await Task.sleep(for: .milliseconds(50))
    }
    expect(vm.current_song_index == 0 && !vm.is_playing && vm.timer == nil && vm.playbackError != nil,
           "natural transition to corrupt B stops with A still identified")

    vm.songs = input
    vm.shuffleEnabled = true
    vm.repeatMode = .off
    var order = [vm.current_song_index]
    vm.next_song()
    order.append(vm.current_song_index)
    vm.next_song()
    order.append(vm.current_song_index)
    expect(Set(order) == [0, 1, 2], "shuffle without repeating visits all items")
    vm.next_song()
    expect(vm.current_song_index == order[2], "non-repeating shuffle stops at its last item")
    vm.previous_song()
    expect(vm.current_song_index == order[1], "shuffle previous uses actual history")
    vm.next_song()
    expect(vm.current_song_index == order[2], "shuffle next returns from history")
    vm.shuffleEnabled = false
    mock.authorization = .authorized
    mock.response = LibrarySnapshot(songs: input)
    vm.load(.appleMusic)
    await vm.waitForLibrary()
    vm.seek(to: 1.25)
    expect(!vm.is_playing && vm.current_time == 1.25, "seek before MusicKit play keeps pause")
    vm.play_pause()
    await vm.waitForPlayback()
    expect(mock.state.time == 1.25 && vm.current_time == 1.25 && vm.is_playing, "initial seek reaches MusicKit")
    mock.delay = .milliseconds(80)
    vm.play_song(at: 1)
    await Task.yield()
    vm.play_song(at: 2)
    await vm.waitForPlayback()
    expect(vm.current_song_index == 2 && mock.state.position == 2 && vm.is_playing,
           "latest rapid MusicKit selection supersedes earlier preparation")
    vm.play_song(at: 1)
    vm.load_songs()
    await vm.waitForPlayback()
    await vm.waitForLibrary()
    expect(vm.source == .local && !vm.is_playing && !mock.state.playing && !vm.preparing && vm.timer == nil,
           "source switch cancels a MusicKit preparation")
    vm.load(.appleMusic)
    vm.load_songs()
    await vm.waitForLibrary()
    try? await Task.sleep(for: .milliseconds(120))
    expect(vm.source == .local && vm.songs.count == 1, "late reads cannot replace the current library")
    vm.songs = []
  }
}
