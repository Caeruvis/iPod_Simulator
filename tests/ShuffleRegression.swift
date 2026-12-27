import AVFoundation
import Foundation

@MainActor final class OutputProbe: ShuffleOutput {
  var messages = [String]()
  var sounds = [String]()
  var playing = false
  func announce(_ message: String?, cue: String?, player: MusicPlayerViewModel) {
    if let message { messages.append(message) }
    if let cue { sounds.append(cue) }
    playing = message != nil || cue != nil
  }
  func stop() { playing = false }
}

extension ReviewRegression {
  @MainActor static func test_shuffle() async {
    let vm = MusicPlayerViewModel(load_library: false)
    let settings = AppPreferences(defaults: nil)
    settings.haptics = false
    let probe = OutputProbe()
    let shuffle = ShuffleController(output: probe, selectionTimeout: .milliseconds(750))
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
    await hold(.voice, 580)
    expect(shuffle.candidate?.id == "all" && probe.sounds.last == "sn01", "voice hold announces current list")
    tap(.next)
    expect(shuffle.candidate?.id == "all" && vm.current_song_index == 0, "single list cycles in place")
    try? await Task.sleep(for: .milliseconds(860))
    expect(shuffle.candidate == nil && vm.player === first && vm.current_time > 1 && vm.is_playing,
           "timeout leaves live stream alone")
    tap(.center)
    let pausedAt = vm.current_time
    vm.savePlaylist(name: "B then C", indices: [1, 2])
    vm.savePlaylist(name: "C", indices: [2])
    await hold(.voice, 580)
    tap(.voice)
    expect(shuffle.candidate?.name == "B then C" && vm.queue.group.id == "all", "voice cycles candidates only")
    tap(.next)
    expect(shuffle.candidate?.name == "C" && vm.player === first, "next cycles without transport")
    try? await Task.sleep(for: .milliseconds(860))
    expect(shuffle.candidate == nil && !vm.is_playing && vm.current_time == pausedAt && vm.player === first,
           "paused timeout preserves track and position")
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
    await hold(.plus, 850)
    let louder = vm.current_volume
    expect(louder > 0.44, "hold increases repeatedly")
    try? await Task.sleep(for: .milliseconds(250))
    expect(vm.current_volume == louder, "no volume step on release")
    vm.setVolume(0.04)
    await hold(.minus, 620)
    expect(vm.current_volume == 0, "volume floor stops")
    shuffle.down(.plus)
    shuffle.cancelPress(.plus)
    shuffle.up(.plus)
    try? await Task.sleep(for: .milliseconds(510))
    expect(vm.current_volume == 0 && shuffle.pressed == nil, "drag out cancels without a tap")
    await hold(.center, 2120)
    expect(shuffle.locked && !vm.is_playing && probe.messages.last == "已锁定", "hold locks without starting")
    tap(.plus); tap(.next); tap(.center)
    expect(vm.current_volume == 0 && vm.current_song_index == 1 && !vm.is_playing, "lock suppresses buttons")
    shuffle.detach()
    expect(!shuffle.battery.is_active && !probe.playing, "detach stops announcements")
    shuffle.attach(vm, settings: settings)
    expect(shuffle.locked, "lock survives device switch")
    await hold(.center, 2120)
    expect(!shuffle.locked && !vm.is_playing, "unlock without play")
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

    // Exercise both bundled cues through the production audio route as well as the probe.
    let real = ShuffleController()
    let audio = vm.player
    settings.sounds = true
    settings.voiceOver = true
    vm.playback_mode = .repeat_all
    real.attach(vm, settings: settings)
    for mode in [ShuffleSwitch.shuffle, .repeatAll] {
      if mode == .repeatAll { vm.pause() }
      let time = vm.current_time
      real.switchTo(mode)
      expect(vm.is_ducked && real.lastAnnouncement == nil, "mode starts a cue without a spoken message")
      for _ in 0..<30 where vm.is_ducked { try? await Task.sleep(for: .milliseconds(50)) }
      try? await Task.sleep(for: .milliseconds(200))
      expect(!vm.is_ducked && vm.player === audio && abs((audio?.volume ?? 0) - vm.current_volume) < 0.01,
             "mode cue releases the original player's volume")
      expect(vm.current_song_index == 2 && (mode == .shuffle
             ? vm.is_playing && vm.current_time > time : !vm.is_playing && vm.current_time == time),
             "changing mode preserves playback or pause")
    }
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
