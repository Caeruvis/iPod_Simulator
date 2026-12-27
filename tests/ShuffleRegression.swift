import AVFoundation
import Foundation

// Keep the real synthesizer configuration and delegate, but drive the callbacks
// deterministically without requiring installed voices or speaking during tests.
private final class ShuffleSpeechProbe: AVSpeechSynthesizer {
  private(set) var utterances: [AVSpeechUtterance] = []
  private(set) var sharedSessions: [Bool] = []

  override func speak(_ utterance: AVSpeechUtterance) {
    utterances.append(utterance)
    sharedSessions.append(usesApplicationAudioSession)
  }

  override func stopSpeaking(at boundary: AVSpeechBoundary) -> Bool { true }

  func finish(_ utterance: AVSpeechUtterance) {
    delegate?.speechSynthesizer?(self, didFinish: utterance)
  }
}

@MainActor final class OutputProbe: ShuffleOutput {
  var messages = [String]()
  var sounds = [String]()
  var playing = false
  private var completion: (() -> Void)?
  func playVolumeStep() { sounds.append("sn00") }
  func announce(_ message: String?, cue: String?, player: MusicPlayerViewModel, completion: (() -> Void)?) {
    stop()
    if let message { messages.append(message) }
    if let cue { sounds.append(cue) }
    playing = message != nil || cue != nil
    self.completion = completion
    if !playing { finish() }
  }
  func finish() {
    let callback = completion
    completion = nil
    playing = false
    callback?()
  }
  func stop() { finish() }
}

extension ReviewRegression {
  @MainActor private static func testShuffleSpeechPlayback() async {
    let service = TestMusicService()
    service.authorization = .authorized
    let output = TestOutputVolume()
    let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    try! FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: root) }
    // Install the same interruption observer as the app, with an empty temporary library.
    let vm = MusicPlayerViewModel(load_library: true,
      media: LocalMedia(bundle: root, documents: root.appending(path: "media")),
      service: service, systemVolume: output, photos: TestPhotos())
    await vm.waitForLibrary()
    let tracks = LibrarySnapshot(songs: Array(songs().prefix(3)), playlists: [
      TrackGroup(id: "mix", name: "清晨 Sky，ナノ", indices: [2, 1])
    ])
    vm.install(tracks, source: .appleMusic)
    vm.play_song(at: 0)
    await vm.waitForPlayback()
    let speech = ShuffleSpeechProbe()
    let localDefault = speech.usesApplicationAudioSession
    let speaker = SpeechHelper { speech }
    let settings = AppPreferences(defaults: nil)
    settings.haptics = false
    settings.voiceOver = true
    settings.sounds = false
    let controls = ShuffleController(output: speaker)
    controls.attach(vm, settings: settings)
    func tap(_ key: ShuffleKey) { controls.down(key); controls.up(key) }
    let session = AVAudioSession.sharedInstance()
    func interrupt(_ target: AnyObject, _ type: AVAudioSession.InterruptionType) {
      NotificationCenter.default.post(name: AVAudioSession.interruptionNotification, object: target,
        userInfo: [AVAudioSessionInterruptionTypeKey: type.rawValue])
    }
    func finishRun() async {
      let count = speech.utterances.count
      speech.finish(speech.utterances[count - 1])
      for _ in 0..<50 where vm.is_ducked && speech.utterances.count == count {
        try? await Task.sleep(for: .milliseconds(5))
      }
    }

    speaker.announce("清晨 Sky，ナノ", cue: nil, player: vm)
    expect(vm.is_ducked && speech.sharedSessions == [false], "MusicKit speech uses its own session")
    await finishRun()
    await finishRun()
    expect(vm.is_ducked && speech.sharedSessions == [false, false, false], "keep mixing across languages")
    service.state.time = 1.25
    await finishRun()
    interrupt(NSObject(), .began)
    interrupt(session, .began)
    interrupt(session, .ended)
    expect(!vm.is_ducked && vm.is_playing && service.state.playing && vm.current_time == 1.25,
           "an interruption around speech completion must not issue a MusicKit pause")
    expect(output.updates.isEmpty && vm.current_song_index == 0, "announcements never change output or queue")
    service.state.playing = false
    interrupt(session, .began)
    expect(!vm.is_playing, "a real MusicKit interruption is reflected in the UI")
    service.state.playing = true
    interrupt(session, .ended)
    expect(vm.is_playing, "MusicKit decides whether playback resumes")

    speaker.announce("One", cue: nil, player: vm)
    let replaced = speech.utterances.last!
    speaker.announce("Two", cue: nil, player: vm)
    speech.finish(replaced)
    await Task.yield()
    expect(vm.is_ducked, "a stale speech callback cannot release a replacement announcement")
    service.state = MusicSnapshot(position: 1, time: 0.4, playing: true)
    service.playbackChanged?()
    await finishRun()
    expect(vm.is_playing && vm.current_song_index == 1 && vm.current_time == 0.4,
           "an automatic advance during speech keeps the new MusicKit entry")
    tap(.voice)
    for _ in 0..<80 where !vm.is_ducked { try? await Task.sleep(for: .milliseconds(10)) }
    expect(vm.is_ducked && controls.lastAnnouncement == "Second，Bob", "voice key announces the new entry")
    tap(.minus)
    for _ in 0..<4 where vm.is_ducked { await finishRun() }
    expect(!vm.is_ducked && service.state.playing && vm.is_playing && vm.current_song_index == 1
           && output.updates.count == 1 && abs((output.level ?? 0) - 0.40) < 0.001,
           "finishing speech respects the user's volume change and ongoing playback")
    speaker.announce("Pause", cue: nil, player: vm)
    tap(.center)
    await finishRun()
    interrupt(session, .ended)
    expect(!vm.is_playing && !service.state.playing && vm.current_time == 0.4,
           "a manual pause during speech cannot be undone by completion or interruption end")
    tap(.center)
    await vm.waitForPlayback()
    // A button lock must not suspend MusicKit or freeze its now-playing entry.
    settings.sounds = true
    let beforeLock = speech.utterances.count
    func toggleLock() async {
      controls.down(.center)
      try? await Task.sleep(for: .milliseconds(2120))
      controls.up(.center)
      for _ in 0..<35 where vm.is_ducked { try? await Task.sleep(for: .milliseconds(50)) }
    }
    await toggleLock()
    tap(.center); tap(.next); tap(.voice); tap(.voice); tap(.minus)
    expect(controls.locked && vm.is_playing && service.state.playing && vm.current_song_index == 1
           && vm.current_time == 0.4 && output.updates.count == 1, "MusicKit keeps playing past locked inputs")
    controls.switchTo(.shuffle)
    expect(controls.locked && service.shuffle && service.state.playing, "locked mode switch reaches MusicKit")
    service.state = MusicSnapshot(position: 2, time: 0.3, playing: true)
    service.playbackChanged?()
    expect(vm.current_song_index == 2 && vm.current_time == 0.3 && vm.is_playing,
           "MusicKit advances normally under a button lock")
    await toggleLock()
    expect(!controls.locked && !vm.is_ducked && vm.is_playing && service.state.playing
           && vm.current_song_index == 2 && vm.current_time == 0.3 && speech.utterances.count == beforeLock,
           "unlock keeps the new entry without asking the synthesizer to speak")
    settings.sounds = false
    controls.down(.voice)
    try? await Task.sleep(for: .milliseconds(610))
    controls.up(.voice)
    expect(controls.candidate?.id == "all" && vm.is_ducked && speech.sharedSessions.last == false,
           "a held VoiceOver key uses the same MusicKit speech session as a title")
    tap(.next)
    let replacedName = speech.utterances.last!
    tap(.previous); tap(.next)
    let firstRun = speech.utterances.count
    speech.finish(replacedName)
    await Task.yield()
    expect(controls.candidate?.id == "mix" && vm.is_ducked && speech.utterances.count == firstRun,
           "returning to the same playlist ignores its old delegate callback")
    tap(.minus)
    service.state = MusicSnapshot(position: 0, time: 0.7, playing: true)
    service.playbackChanged?()
    await finishRun()
    await finishRun()
    try? await Task.sleep(for: .milliseconds(2240))
    expect(controls.candidate?.id == "mix" && vm.is_ducked && speech.utterances.count == firstRun + 2
           && speech.utterances.last?.speechString.contains("ナノ") == true,
           "two seconds during the last language run cannot dismiss the list")
    let expired = speech.utterances.last!
    await finishRun()
    expect(!vm.is_ducked && controls.candidate?.id == "mix", "volume returns as soon as the name finishes")
    try? await Task.sleep(for: .milliseconds(1800))
    expect(controls.candidate?.id == "mix", "the user has two full seconds after the last language")
    try? await Task.sleep(for: .milliseconds(430))
    expect(controls.candidate == nil && !vm.is_ducked && vm.is_playing && service.state.playing
           && vm.current_song_index == 0 && vm.current_time == 0.7 && output.updates.count == 2
           && abs((output.level ?? 0) - 0.35) < 0.001,
           "list timeout keeps the latest MusicKit entry, play state and user volume")
    speaker.announce("Power", cue: nil, player: vm)
    speech.finish(expired)
    await Task.yield()
    expect(vm.is_ducked, "a late completion from the expired list does not stop new speech")
    let interrupted = speech.utterances.last!
    controls.switchTo(.off)
    speech.finish(interrupted)
    await Task.yield()
    expect(!vm.is_ducked && !vm.is_playing && !service.state.playing, "late speech completion respects OFF")
    controls.detach()

    vm.install(tracks, source: .local)
    vm.play_song(at: 0)
    let audio = vm.player
    speaker.announce("Local", cue: nil, player: vm)
    expect(speech.sharedSessions.last == localDefault, "return to the local audio policy after MusicKit")
    vm.setVolume(0.36)
    interrupt(NSObject(), .began)
    await finishRun()
    try? await Task.sleep(for: .milliseconds(230))
    expect(vm.is_playing && vm.player === audio && audio?.isPlaying == true
           && abs((audio?.volume ?? 0) - 0.36) < 0.01, "ongoing local playback restores the latest volume")
    controls.attach(vm, settings: settings)
    controls.down(.voice)
    try? await Task.sleep(for: .milliseconds(620))
    controls.up(.voice)
    tap(.plus)
    let progress = vm.current_time
    expect(vm.is_ducked && (audio?.volume ?? 1) < 0.1, "list narration ducks local music")
    try? await Task.sleep(for: .milliseconds(2130))
    expect(controls.candidate != nil && vm.is_ducked, "a long local name keeps the list open")
    await finishRun()
    try? await Task.sleep(for: .milliseconds(950))
    expect(controls.candidate != nil && !vm.is_ducked && abs((audio?.volume ?? 0) - 0.41) < 0.01,
           "the latest volume is restored during the decision period")
    tap(.minus)
    try? await Task.sleep(for: .milliseconds(1310))
    expect(controls.candidate != nil && !vm.is_ducked, "volume input after speech gives a fresh two seconds")
    try? await Task.sleep(for: .milliseconds(930))
    expect(controls.candidate == nil && vm.player === audio && audio?.isPlaying == true
           && vm.current_time > progress && !vm.is_ducked && abs((audio?.volume ?? 0) - 0.36) < 0.01,
           "closing the list keeps the adjusted volume and same playing track")
    controls.detach()
    interrupt(session, .began)
    expect(!vm.is_playing && audio?.isPlaying == false, "a real app session interruption still pauses local audio")
    vm.songs = []
  }

  @MainActor private static func testShuffleScanning() async {
    let settings = AppPreferences(defaults: nil)
    settings.haptics = false
    settings.sounds = false
    let probe = OutputProbe()
    let controls = ShuffleController(output: probe)
    let service = TestMusicService()
    let output = TestOutputVolume()
    let vm = MusicPlayerViewModel(load_library: false, service: service, systemVolume: output)
    let tracks = LibrarySnapshot(songs: Array(songs().prefix(3)))
    let times: [Duration] = [.milliseconds(450), .milliseconds(1450), .milliseconds(4450), .seconds(20)]
    expect(times.map { ShuffleKey.next.seekStep(after: $0) } == [2, 4, 10, 10], "accelerating forward scan with cap")
    expect(times.map { ShuffleKey.previous.seekStep(after: $0) } == [-2, -4, -10, -10], "symmetric reverse scan")

    vm.install(tracks, source: .local)
    vm.play_song(at: 0)
    controls.attach(vm, settings: settings)
    vm.seek(to: vm.duration - 1.5)
    controls.down(.next)
    try? await Task.sleep(for: .milliseconds(1090))
    controls.up(.next)
    expect(vm.current_song_index == 1 && vm.is_playing && (vm.player?.currentTime ?? 99) < 1.25,
           "cross once into the next track at normal speed, no trailing skip on release")
    vm.pause()
    vm.seek(to: vm.duration - 0.5)
    controls.down(.next)
    try? await Task.sleep(for: .milliseconds(860))
    controls.up(.next)
    expect(vm.current_song_index == 2 && vm.current_time == 0 && !vm.is_playing,
           "paused scan crosses once at zero and stays paused")
    vm.seek(to: 1)
    controls.down(.previous)
    try? await Task.sleep(for: .milliseconds(860))
    controls.up(.previous)
    expect(vm.current_song_index == 2 && vm.current_time == 0, "reverse hold stops at zero without a previous tap")
    vm.repeatMode = .off
    expect(!vm.scanTrack(by: 100, from: vm.playbackEntry!) && vm.current_time == vm.duration && !vm.is_playing,
           "end of queue with repeat off")
    vm.repeatMode = .one
    expect(!vm.scanTrack(by: 100, from: vm.playbackEntry!) && vm.current_time == 0 && vm.current_song_index == 2,
           "a repeated entry also consumes a hold")
    controls.detach()

    vm.repeatMode = .all
    vm.install(tracks, source: .appleMusic)
    vm.play_song(at: 0)
    await vm.waitForPlayback()
    controls.attach(vm, settings: settings)
    controls.down(.next)
    try? await Task.sleep(for: .milliseconds(960))
    controls.up(.next)
    await vm.waitForPlayback()
    expect(vm.current_song_index == 1 && vm.current_time == 0 && vm.is_playing && service.state.playing,
           "MusicKit prepares exactly one new entry on a held forward scan")
    controls.down(.next)
    service.state = MusicSnapshot(position: 2, time: 0.2, playing: true)
    service.playbackChanged?()
    try? await Task.sleep(for: .milliseconds(840))
    controls.up(.next)
    expect(vm.current_song_index == 2 && vm.current_time == 0.2 && vm.is_playing,
           "an automatic MusicKit handoff after touch-down consumes the hold")
    controls.down(.previous)
    service.state = MusicSnapshot(position: 0, time: 0.3, playing: true)
    try? await Task.sleep(for: .milliseconds(730))
    controls.up(.previous)
    expect(vm.current_song_index == 0 && vm.current_time == 0.3, "a reverse hold cannot seek a new entry")
    settings.sounds = true
    output.level = 0.15
    controls.down(.minus)
    try? await Task.sleep(for: .milliseconds(1170))
    controls.up(.minus)
    expect(vm.is_playing && output.level == 0 && output.updates.count == 3
           && probe.sounds == ["sn00", "sn00", "sn00"], "exactly one cue per MusicKit step down to zero")
    output.level = nil
    controls.down(.plus)
    try? await Task.sleep(for: .milliseconds(620))
    controls.up(.plus)
    expect(output.updates.count == 3 && probe.sounds.count == 3, "unavailable output generates no steps or cues")
    controls.detach()
    vm.songs = []
  }

  @MainActor static func test_shuffle() async {
    await testShuffleSpeechPlayback()
    await testShuffleScanning()
    let vm = MusicPlayerViewModel(load_library: false)
    let settings = AppPreferences(defaults: nil)
    settings.haptics = false
    let probe = OutputProbe()
    let shuffle = ShuffleController(output: probe)
    func tap(_ key: ShuffleKey) { shuffle.down(key); shuffle.up(key) }
    func hold(_ key: ShuffleKey, _ millis: Int) async {
      shuffle.down(key)
      try? await Task.sleep(for: .milliseconds(millis))
      shuffle.up(key)
    }
    shuffle.attach(vm, settings: settings)
    expect(shuffle.mode == .off && !shuffle.battery.is_active, "off on initial attach")
    shuffle.switchTo(.shuffle)
    expect(shuffle.battery.is_active && vm.shuffleEnabled, "shuffle enables notice immediately")
    expect(probe.messages.isEmpty && probe.sounds.last == "sn02", "shuffle uses only its original cue")
    let afterShuffle = probe.sounds
    shuffle.switchTo(.shuffle)
    expect(probe.sounds == afterShuffle, "selecting the same mode does not replay its cue")
    shuffle.switchTo(.repeatAll)
    expect(shuffle.battery.is_active && !vm.shuffleEnabled, "repeat keeps notices")
    expect(probe.sounds == afterShuffle + ["sn03"] && probe.messages.isEmpty && shuffle.lastAnnouncement == nil,
           "repeat has a distinct cue and never queues mode speech")
    shuffle.switchTo(.off)
    expect(!shuffle.battery.is_active && !probe.playing && probe.messages.isEmpty, "off clears notice and stops output")
    settings.sounds = false
    let muted = probe.sounds
    shuffle.switchTo(.shuffle)
    shuffle.switchTo(.repeatAll)
    expect(!probe.playing && probe.sounds == muted && probe.messages.isEmpty, "no spoken fallback when cues are disabled")
    settings.sounds = true
    settings.voiceOver = false
    shuffle.switchTo(.shuffle)
    expect(probe.sounds == muted + ["sn02"] && probe.messages.isEmpty, "cues work with voice disabled")
    settings.voiceOver = true
    tap(.voice)
    shuffle.switchTo(.repeatAll)
    try? await Task.sleep(for: .milliseconds(425))
    expect(probe.sounds.last == "sn03" && probe.messages.isEmpty, "switching cancels delayed speech from a pending tap")
    tap(.center)
    expect(probe.messages.last == "没有歌曲", "announce empty library")
    await hold(.voice, 580)
    expect(shuffle.candidate == nil && !vm.is_playing, "empty list has no candidates")
    vm.songs = Array(songs().prefix(3))
    vm.play_song(at: 0)
    let first = vm.player
    shuffle.down(.voice)
    try? await Task.sleep(for: .milliseconds(600))
    probe.finish()
    try? await Task.sleep(for: .milliseconds(2150))
    shuffle.up(.voice)
    expect(shuffle.candidate?.id == "all" && probe.sounds.last == "sn01", "holding voice is not idle time")
    try? await Task.sleep(for: .milliseconds(1100))
    tap(.next)
    expect(shuffle.candidate?.id == "all" && vm.current_song_index == 0, "single list cycles in place")
    probe.finish()
    try? await Task.sleep(for: .milliseconds(1820))
    expect(shuffle.candidate != nil && !probe.playing, "selection stays open after narration finishes")
    try? await Task.sleep(for: .milliseconds(380))
    expect(shuffle.candidate == nil && !probe.playing && vm.player === first && vm.current_time > 1 && vm.is_playing,
           "two idle seconds close selection and leave live playback alone")
    tap(.center)
    let pausedAt = vm.current_time
    vm.savePlaylist(name: "B then C", indices: [1, 2])
    vm.savePlaylist(name: "C", indices: [2])
    await hold(.voice, 580)
    tap(.voice)
    expect(shuffle.candidate?.name == "B then C" && vm.queue.group.id == "all", "voice cycles candidates only")
    tap(.next)
    expect(shuffle.candidate?.name == "C" && vm.player === first, "next cycles without transport")
    shuffle.down(.plus)
    probe.finish()
    try? await Task.sleep(for: .milliseconds(2130))
    expect(shuffle.candidate?.name == "C", "holding a volume key is not idle time")
    shuffle.cancelPress(.plus)
    try? await Task.sleep(for: .milliseconds(2210))
    expect(shuffle.candidate == nil && !probe.playing && !vm.is_playing && vm.current_time == pausedAt
           && vm.queue.group.id == "all" && vm.player === first,
           "a drag out re-arms timeout and preserves the paused queue, track and position")
    await hold(.voice, 580)
    tap(.next); tap(.center)
    expect(vm.queue.group.name == "B then C" && vm.current_song_index == 1 && vm.is_playing,
           "confirm replaces queue without pausing")
    tap(.next)
    expect(vm.current_song_index == 2, "short next")
    vm.seek(to: 11)
    tap(.previous)
    expect(vm.current_song_index == 2 && vm.current_time < 0.25, "previous restarts beyond ten")
    tap(.previous)
    expect(vm.current_song_index == 1, "previous below ten")
    tap(.center)
    vm.seek(to: 2)
    await hold(.next, 840)
    let advanced = vm.current_time
    expect(advanced >= 6 && vm.current_song_index == 1 && !vm.is_playing, "continuous paused advance")
    try? await Task.sleep(for: .milliseconds(250))
    expect(vm.current_time == advanced, "release stops seek")
    await hold(.previous, 680)
    expect(vm.current_time < advanced && vm.current_song_index == 1, "continuous reverse no trailing skip")
    vm.setVolume(0.3)
    tap(.plus)
    expect(abs(vm.current_volume - 0.35) < 0.001, "single step volume")
    let beforeHold = probe.sounds.count
    await hold(.plus, 850)
    let louder = vm.current_volume
    expect(louder > 0.44, "hold increases repeatedly")
    let steps = Int(((louder - 0.35) / 0.05).rounded())
    expect(Array(probe.sounds.dropFirst(beforeHold)) == Array(repeating: "sn00", count: steps),
           "one volume cue per increment while paused")
    try? await Task.sleep(for: .milliseconds(250))
    expect(vm.current_volume == louder && probe.sounds.count == beforeHold + steps, "no extra step or cue on release")
    vm.setVolume(0.04)
    await hold(.minus, 620)
    tap(.minus)
    expect(vm.current_volume == 0 && probe.sounds.count == beforeHold + steps + 1, "only the final step to zero sounds")
    vm.setLimit(0.4)
    vm.setVolume(0.30)
    tap(.center)
    let beforePlaying = probe.sounds.count
    await hold(.plus, 910)
    expect(vm.is_playing && vm.current_volume == 0.4 && probe.sounds.count == beforePlaying + 2,
           "each increment through the configured ceiling sounds during playback")
    settings.sounds = false
    await hold(.minus, 720)
    expect(vm.current_volume < 0.36 && probe.sounds.count == beforePlaying + 2, "muting cues preserves held volume")
    settings.sounds = true
    tap(.center)
    vm.setLimit(1)
    vm.setVolume(0)
    shuffle.down(.plus)
    shuffle.cancelPress(.plus)
    shuffle.up(.plus)
    try? await Task.sleep(for: .milliseconds(510))
    expect(vm.current_volume == 0 && shuffle.pressed == nil, "drag out cancels without a tap")
    let spoken = probe.messages
    let lastAnnouncement = shuffle.lastAnnouncement
    let beforeLock = probe.sounds
    await hold(.center, 2120)
    expect(shuffle.locked && !vm.is_playing, "hold locks without starting")
    expect(probe.sounds == beforeLock + ["sn07"] && probe.messages == spoken
           && shuffle.lastAnnouncement == lastAnnouncement, "lock plays only its cue, even with voice enabled")
    tap(.plus); tap(.next); tap(.center)
    expect(vm.current_volume == 0 && vm.current_song_index == 1 && !vm.is_playing, "lock suppresses buttons")
    expect(probe.sounds == beforeLock + ["sn07"] && probe.messages == spoken, "locked taps stay silent")
    shuffle.detach()
    expect(!shuffle.battery.is_active && !probe.playing, "detach stops announcements")
    shuffle.attach(vm, settings: settings)
    expect(shuffle.locked, "lock survives device switch")
    // Reattaching can issue its own low-battery cue. Measure the unlock separately.
    let beforeUnlock = probe.sounds
    await hold(.center, 2120)
    expect(!shuffle.locked && !vm.is_playing, "unlock without play")
    let afterUnlock = beforeUnlock + ["sn06"]
    expect(probe.sounds == afterUnlock && probe.messages == spoken && shuffle.lastAnnouncement == lastAnnouncement,
           "unlock plays only its cue")
    settings.sounds = false
    let originalQueue = vm.queue
    await hold(.voice, 580)
    tap(.next)
    expect(shuffle.candidate?.id != nil && shuffle.candidate?.id != originalQueue.group.id, "pending playlist")
    let listMessages = probe.messages
    await hold(.center, 2120)
    expect(shuffle.locked && !probe.playing && shuffle.candidate == nil
           && vm.queue == originalQueue && !vm.is_playing, "silent lock cancels pending list without selecting it")
    await hold(.center, 2120)
    expect(!shuffle.locked && !probe.playing && probe.messages == listMessages && probe.sounds == afterUnlock,
           "muted lock and unlock have no speech fallback")
    settings.sounds = true
    tap(.voice)
    try? await Task.sleep(for: .milliseconds(430))
    expect(probe.messages.last == "Second，Bob", "single tap reads title and artist")
    tap(.voice); tap(.voice)
    expect(probe.messages.last?.contains("电量") == true, "double tap reads battery")
    settings.voiceOver = false
    settings.sounds = false
    let counts = (probe.messages.count, probe.sounds.count)
    tap(.plus); tap(.voice); tap(.voice)
    expect(counts == (probe.messages.count, probe.sounds.count), "disabled voice and cue produce no output")
    shuffle.down(.next)
    shuffle.switchTo(.off)
    let old = vm.current_time
    try? await Task.sleep(for: .milliseconds(530))
    shuffle.up(.next)
    expect(vm.current_time == old && vm.current_song_index == 1, "off cancels held track action")
    shuffle.switchTo(.shuffle)
    shuffle.down(.plus)
    shuffle.detach()
    let last = vm.current_volume
    try? await Task.sleep(for: .milliseconds(530))
    expect(vm.current_volume == last && !shuffle.battery.is_active, "detach cancels volume action")
    vm.setVolume(0.44)
    let speaker = SpeechHelper()
    let music = vm.player
    speaker.announce(nil, cue: "sn01", player: vm)
    expect(vm.player === music && vm.is_ducked && !vm.is_playing, "real cue uses independent player")
    try? await Task.sleep(for: .milliseconds(800))
    expect(vm.player === music && !vm.is_ducked && abs((music?.volume ?? 0) - 0.44) < 0.01,
           "cue ends with original volume")
    vm.play_pause()
    speaker.announce(nil, cue: "sn01", player: vm)
    try? await Task.sleep(for: .milliseconds(700))
    expect(vm.player === music && vm.is_playing && !vm.is_ducked, "playing cue leaves queue intact")
    shuffle.attach(vm, settings: settings)
    shuffle.switchTo(.off)
    try? await Task.sleep(for: .milliseconds(320))
    expect(!vm.is_playing && vm.timer == nil && abs((vm.player?.volume ?? 0) - 0.44) < 0.001,
           "power off completes the fade and preserves normal volume")
    shuffle.switchTo(.repeatAll)
    tap(.center)
    shuffle.switchTo(.off)
    shuffle.switchTo(.repeatAll)
    tap(.center)
    try? await Task.sleep(for: .milliseconds(320))
    expect(vm.is_playing && vm.player === music, "quick power cycle cannot pause a resumed track")
    shuffle.switchTo(.off)
    shuffle.detach()
    vm.play_song(at: 2)
    try? await Task.sleep(for: .milliseconds(300))
    expect(vm.is_playing && vm.current_song_index == 2, "leaving during a fade cannot affect another device")

    // Exercise the bundled cues while monitoring every request to the synthesizer.
    let speech = ShuffleSpeechProbe()
    let real = ShuffleController(output: SpeechHelper { speech })
    let audio = vm.player
    settings.sounds = true
    settings.voiceOver = true
    vm.playback_mode = .repeat_all
    real.attach(vm, settings: settings)
    let playhead = vm.current_time
    real.down(.center)
    try? await Task.sleep(for: .milliseconds(2170))
    real.up(.center)
    for _ in 0..<35 where vm.is_ducked { try? await Task.sleep(for: .milliseconds(50)) }
    expect(real.locked && vm.player === audio && audio?.isPlaying == true && vm.is_playing
           && vm.current_time > playhead && !vm.is_ducked, "lock lets the same song continue playing")
    let lockedVolume = vm.current_volume
    for key in [ShuffleKey.previous, .next, .plus, .minus, .voice] {
      real.down(key)
      expect(real.pressed == nil, "lock rejects \(key) before scheduling its tap or hold")
      real.up(key)
    }
    real.down(.center); real.up(.center)
    expect(vm.is_playing && vm.player === audio && vm.current_volume == lockedVolume
           && real.candidate == nil && speech.utterances.isEmpty, "no transport or voice action while locked")
    for mode in [ShuffleSwitch.shuffle, .repeatAll] {
      if mode == .repeatAll { vm.pause() }
      let time = vm.current_time
      real.switchTo(mode)
      expect(real.locked && real.mode == mode && vm.shuffleEnabled == (mode == .shuffle),
             "the top mode switch remains available while locked")
      expect(vm.is_ducked && real.lastAnnouncement == nil, "mode starts a cue without a spoken message")
      for _ in 0..<30 where vm.is_ducked { try? await Task.sleep(for: .milliseconds(50)) }
      try? await Task.sleep(for: .milliseconds(200))
      expect(!vm.is_ducked && vm.player === audio && abs((audio?.volume ?? 0) - vm.current_volume) < 0.01,
             "mode cue releases the original player's volume")
      expect(vm.current_song_index == 2 && (mode == .shuffle
             ? vm.is_playing && vm.current_time > time : !vm.is_playing && vm.current_time == time),
             "changing mode preserves playback or pause")
    }
    vm.play_pause()
    expect(vm.is_playing && real.locked, "playback remains independent of the button lock")
    real.switchTo(.off)
    try? await Task.sleep(for: .milliseconds(340))
    expect(real.mode == .off && !vm.is_playing && !real.battery.is_active && speech.utterances.isEmpty,
           "OFF stops playback even while locked and lock cues never reach the synthesizer")
    real.detach()
    let battery = BatteryNotice()
    var warnings = 0
    battery.onLow = { warnings += 1 }
    battery.is_active = true
    battery.check(0.9)
    let baseline = warnings
    battery.check(-1); battery.check(0.19); battery.check(0.12)
    expect(warnings == baseline + 1, "unknown charge ignored and low alert sent only once")
    battery.check(0.65); battery.check(0.15); battery.is_active = false
    battery.check(0.8); battery.check(0.1)
    expect(warnings == baseline + 2, "recharged battery re-arms warning, detach silences it")
    vm.songs = []
  }
}
