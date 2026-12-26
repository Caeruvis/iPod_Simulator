import AVFoundation
import Foundation
import MusicKit

/// No account, network or library permission is needed in the simulator.
@MainActor
final class TestMusicService: PersonalMusic {
  var authorization: MusicAuthorization.Status = .notDetermined
  var response = LibrarySnapshot()
  var fail = false
  var delay: Duration = .zero
  var state = MusicSnapshot(time: 0, playing: false)
  var prepared: [String] = []
  var repeatMode: RepeatMode?
  var shuffle = false
  var requests = 0
  var reads = 0
  func requestAccess() async -> MusicAuthorization.Status {
    requests += 1
    authorization = .denied
    return authorization
  }
  func library() async throws -> LibrarySnapshot {
    reads += 1
    if fail { throw MusicError.library }
    try await Task.sleep(for: delay)
    return response
  }
  func setModes(shuffle: Bool, repeatMode: RepeatMode) {
    self.shuffle = shuffle
    self.repeatMode = repeatMode
  }
  func prepare(_ songs: [Song], startingAt offset: Int) async throws {
    try await Task.sleep(for: delay)
    if fail { throw MusicError.unavailable }
    prepared = songs.map(\.name)
    state = MusicSnapshot(position: offset, time: 0, playing: false)
  }
  func play() async throws { state.playing = true }
  func pause() { state.playing = false }
  func stop() { state = MusicSnapshot(time: 0, playing: false) }
  func seek(_ seconds: TimeInterval) { state.time = seconds }
  func snapshot() -> MusicSnapshot { state }
}

extension ReviewRegression {
  @MainActor static func test_playback_and_library() async {
    let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    try! FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: root) }
    let media = LocalMedia(bundle: root, documents: root.appending(path: "import"))
    let mock = TestMusicService()
    let vm = MusicPlayerViewModel(load_library: false, media: media, service: mock)
    vm.load_songs()
    await vm.waitForLibrary()
    expect(vm.libraryState == .empty && vm.current_song == nil, "a real empty scan completes")
    vm.play_pause()
    expect(vm.player == nil && vm.timer == nil, "empty transport is safe")
    let missing = LocalMedia(bundle: root.appending(path: "missing"), documents: root)
    let unreadable = MusicPlayerViewModel(load_library: false, media: missing)
    unreadable.load_songs()
    await unreadable.waitForLibrary()
    if case .failed = unreadable.libraryState { checks += 1 } else { fatalError("failed scan") }
    try! FileManager.default.createDirectory(at: missing.bundle, withIntermediateDirectories: true)
    unreadable.retry()
    await unreadable.waitForLibrary()
    expect(unreadable.libraryState == .empty, "retry recovers a failed scan")
    let source = (Bundle.main.resourceURL ?? Bundle.main.bundleURL).appending(path: "first.mp3")
    await vm.importFiles([source, source], kind: .podcast)
    expect(vm.songs.count == 2 && vm.songs[0].id != vm.songs[1].id, "imports do not overwrite")
    expect(vm.songs.allSatisfy { $0.kind == .podcast && $0.duration > 14 }, "real metadata and kind")
    expect(vm.songs.allSatisfy { $0.artwork != nil } && vm.artworkIndices == [0, 1],
           "embedded artwork loads into the local library")
    expect(vm.albums.count == 1 && vm.albums.first?.song_indices == [0, 1],
           "identical embedded covers keep album tracks together")
    expect(vm.groups(.podcasts).count == 1 && vm.groups(.books).isEmpty, "separate spoken categories")
    vm.play_song(at: 0)
    vm.seek(to: 7)
    vm.pause()
    vm.play_song(at: 1)
    vm.play_song(at: 0)
    expect(abs(vm.current_time - 7) < 0.5, "episode resumes by file identity")
    vm.pause()
    var list = Array(songs().prefix(3))
    list[1] = Song(name: "Broken", artist: "Alice", file_name: "broken.mp3", duration: 2)
    vm.install(LibrarySnapshot(songs: list), source: .local)
    vm.setVolume(0.34)
    expect(vm.play_song(at: 0), "real MP3 starts")
    vm.seek(to: 4)
    let playerA = vm.player
    let timerA = vm.timer
    expect(!vm.play_song(at: 1), "corrupt track rejected")
    expect(vm.player === playerA && vm.timer === timerA && vm.player?.isPlaying == true,
           "old audio and clock still running")
    expect(vm.current_song?.name == "First" && vm.is_playing && vm.current_time >= 4,
           "failure leaves A's metadata and time")
    expect(vm.playbackError != nil, "error exposed")
    expect(vm.play_song(at: 2) && vm.playbackError == nil, "recover after corrupt file")
    if let playerA { vm.audioPlayerDidFinishPlaying(playerA, successfully: true) }
    await Task.yield()
    expect(vm.current_song_index == 2, "stale finish cannot change the new track")
    vm.pause()
    vm.seek(to: -3)
    expect(vm.current_time == 0 && !vm.is_playing, "negative seek clamps without resuming")
    vm.seek(to: 3_600)
    expect(vm.current_time == vm.duration && !vm.is_playing, "upper seek clamps")
    vm.seek(to: .nan)
    expect(vm.current_time.isFinite, "invalid seek rejected")
    vm.seek(to: 3)
    vm.setLimit(0.5)
    vm.setVolume(2)
    expect(vm.current_volume == 0.5 && vm.player?.volume == 0.5, "volume limit reaches AVAudioPlayer")
    vm.setVolume(-1)
    expect(vm.current_volume == 0, "volume floor")
    vm.setVolume(0.32)
    vm.rate(6)
    expect(vm.currentRating == 5, "rating cap")
    let album = TrackGroup(id: "custom", name: "Pair", indices: [0, 2])
    vm.play(album)
    expect(vm.currentRating == 0, "different song rating")
    vm.next_song()
    expect(vm.currentRating == 5 && vm.current_song_index == 2, "filtered queue follows indices")
    vm.next_song()
    expect(vm.current_song_index == 0, "filtered repeat wraps")
    vm.repeatMode = .off
    vm.next_song()
    vm.next_song()
    expect(vm.current_song_index == 2, "repeat disabled stops at end")
    vm.pause()
    vm.shuffleEnabled = true
    vm.repeatMode = .all
    for _ in 0..<8 { vm.next_song(); expect([0, 2].contains(vm.current_song_index), "shuffle stays in group") }
    vm.savePlaylist(name: "Favourites", indices: [2, 0])
    expect(vm.playlists.first?.indices == [2, 0], "real playlist retains order")
    vm.load(.appleMusic, requestAccess: true)
    await vm.waitForLibrary()
    expect(mock.requests == 1 && mock.reads == 0, "no reading before authorization")
    expect(vm.source == .local && vm.queue.group == album, "denial preserves local queue")
    mock.authorization = .restricted
    vm.load(.appleMusic)
    await vm.waitForLibrary()
    expect(vm.source == .local && vm.authorization == .restricted, "restricted library remains local")
    mock.authorization = .authorized
    mock.delay = .milliseconds(20)
    vm.load(.appleMusic)
    try? await Task.sleep(for: .milliseconds(5))
    expect(vm.libraryState == .loading, "loading distinguished from empty")
    await vm.waitForLibrary()
    expect(vm.source == .appleMusic && vm.libraryState == .empty, "approved empty library")
    mock.fail = true
    vm.retry()
    await vm.waitForLibrary()
    if case .failed = vm.libraryState { checks += 1 } else { fatalError("music read failure") }
    mock.fail = false
    mock.response = LibrarySnapshot(songs: Array(songs().prefix(3)), playlists: [album])
    vm.retry()
    await vm.waitForLibrary()
    expect(vm.libraryState == .ready && vm.playlists == [album], "approved library retry with playlists")
    vm.play(album, position: 1)
    await vm.waitForPlayback()
    expect(mock.prepared == ["First", "Third"] && vm.player == nil && vm.is_playing,
           "one music engine for the selected list")
    vm.pause()
    vm.seek(to: 1)
    expect(!vm.is_playing && mock.state.time == 1, "paused Apple seek")
    vm.play_pause()
    await vm.waitForPlayback()
    expect(vm.is_playing && mock.state.time == 1, "resume without replacing queue")
    vm.playback_mode = .repeat_all
    vm.next_song()
    await vm.waitForPlayback()
    expect(vm.current_song_index == 0 && mock.state.playing && mock.repeatMode == .all, "Apple next")
    mock.state = MusicSnapshot(position: 1, time: 1.2, playing: false)
    vm.syncMusic()
    expect(vm.current_song_index == 2 && vm.current_time == 1.2 && !vm.is_playing, "external transport sync")
    mock.fail = true
    vm.play(album)
    await vm.waitForPlayback()
    expect(!vm.is_playing && vm.playbackError != nil && !vm.preparing, "Apple playback failure")
    mock.fail = false
    vm.play(album)
    vm.pause()
    await vm.waitForPlayback()
    expect(!mock.state.playing && !vm.preparing && vm.timer == nil, "cancelled preparation stays silent")
    mock.authorization = .denied
    vm.checkAuthorization()
    await vm.waitForLibrary()
    expect(vm.source == .local && vm.songs.count == 2, "revoked permission restores local access")
    vm.songs = []
  }
}
