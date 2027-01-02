import Foundation
import UIKit
import SwiftUI
import MediaPlayer
import AVFoundation

@main
@MainActor
struct ReviewRegression {
  static var checks = 0

  static func expect(_ condition: @autoclosure () -> Bool, _ message: String) {
    guard condition() else { fatalError("FAIL: \(message)") }
    checks += 1
  }

  @MainActor
  static func main() async {
    test_empty_library()
    test_album_grouping()
    await test_library_albums()
    test_selection_and_modes()
    await test_playback_and_library()
    await test_transitions()
    await test_classic()
    await test_release_behaviors()
    test_classic_motion()
    test_classic_artwork()
    test_pod_fonts()
    test_in_device_preferences()
    await test_shuffle()
    await test_nano_and_preferences()
    test_wheel()
    test_marquee()
    test_battery()
    await test_conversion()
    let missing = await Song.load(from: "missing-resource.mp3")
    expect(missing == nil, "missing song guard")
    print("PASS: \(checks) regression checks")
  }

  @MainActor
  static func test_empty_library() {
    let model = MusicPlayerViewModel(load_library: false)
    for mode in PlaybackMode.allCases {
      model.playback_mode = mode
      model.next_song()
      model.previous_song()
      model.play_pause()
      model.play_from_beginning()
      model.seek(to: 5)
      model.fade_out_and_stop()
      model.load_current_song()
      expect(model.current_song == nil, "empty selection for \(mode)")
      expect(!model.is_playing && model.player == nil && model.timer == nil, "empty playback stops")
      expect(model.current_time == 0 && model.duration == 1, "empty progress resets")
      expect(MPNowPlayingInfoCenter.default().nowPlayingInfo == nil, "empty metadata clears")
    }
    model.current_song_index = Int.max
    expect(model.current_song == nil, "out of bounds getter is safe")
    model.next_song()
    expect(model.current_song_index == 0, "empty invalid index resets")
  }

  static func songs() -> [Song] {
    [
      Song(name: "First", artist: "Alice", file_name: "first.mp3", duration: 2, album: " Shared "),
      Song(name: "Second", artist: "Bob", file_name: "second.mp3", duration: 2, album: "Shared"),
      Song(name: "Third", artist: "Alice", file_name: "third.mp3", duration: 2, album: "Solo"),
      Song(name: "Fourth", artist: "Alice", file_name: "first.mp3", duration: 2, album: " ")
    ]
  }

  @MainActor
  static func test_album_grouping() {
    let model = MusicPlayerViewModel(load_library: false)
    model.songs = songs()
    expect(model.artists == ["Alice", "Bob"], "artists reflect artist metadata")
    expect(model.albums.count == 3, "whitespace normalized groups")
    let shared = model.albums.first { $0.name == "Shared" }!
    expect(shared.song_indices == [0, 1], "song order preserved in group")
    expect(shared.artist == "多位艺术家", "mixed artist label preserved")
    expect(model.albums.contains { $0.name == "未知专辑" }, "blank album fallback")
    expect(model.albums.first?.artist == "Alice", "artist sorting preserved")
    let image = UIGraphicsImageRenderer(size: CGSize(width: 1, height: 1)).image { context in
      UIColor.red.setFill()
      context.fill(CGRect(x: 0, y: 0, width: 1, height: 1))
    }
    var inputs = songs()
    inputs[1].artwork = image
    expect(AlbumGrouping.make_albums(from: inputs).count == 4, "ambiguous local compilations with differing artwork stay separate")
    inputs[0].albumArtist = "Compilation"
    inputs[1].albumArtist = "Compilation"
    let tagged = AlbumGrouping.make_albums(from: inputs)
    expect(tagged.count == 3 && tagged.contains { $0.song_indices == [0, 1] && $0.artworkIndex == 1 },
           "shared local album artist merges mixed covers and finds a usable image")
    var solo = inputs[0]
    solo.albumArtist = ""
    var sameArtist = solo
    sameArtist.album = "shared"
    sameArtist.artwork = image
    expect(AlbumGrouping.make_albums(from: [solo, sameArtist]).count == 1,
           "local songs by the same artist ignore missing cover art and album capitalization")
    model.songs = []
    expect(model.artists.isEmpty && model.albums.isEmpty, "derived library clears")
  }

  @MainActor
  static func test_selection_and_modes() {
    let model = MusicPlayerViewModel(load_library: false)
    model.songs = Array(songs().prefix(3))
    model.current_song_index = Int.max
    expect(model.current_song == nil, "invalid large index is optional")
    model.load_current_song()
    expect(model.current_song_index == 0 && model.current_song?.name == "First", "load normalizes selection")
    model.current_song_index = -1
    model.load_current_song()
    expect(model.current_song_index == 0, "negative index normalizes")
    model.playback_mode = .repeat_all
    model.current_song_index = 2
    model.next_song()
    expect(model.current_song_index == 0, "repeat all wraps forward")
    model.playback_mode = .repeat_one
    model.next_song()
    expect(model.current_song_index == 0, "repeat one keeps selection")
    model.load_current_song()
    model.player?.currentTime = 12
    model.current_time = 12
    model.previous_song()
    expect(model.current_song_index == 0 && model.current_time == 0, "previous after ten seconds restarts")
    model.player?.currentTime = 0
    model.previous_song()
    expect(model.current_song_index == 2, "previous wraps below ten seconds")
    model.playback_mode = .shuffle
    var visited = Set<Int>()
    for _ in 0..<3 {
      model.next_song()
      visited.insert(model.current_song_index)
    }
    expect(visited == Set(0..<3), "shuffle visits each song before refilling")
    model.songs = [songs()[0]]
    for _ in 0..<4 { model.next_song() }
    expect(model.current_song_index == 0, "shuffle queue follows a smaller library")
    model.play_song(at: Int.max)
    expect(model.current_song_index == 0, "invalid requested song is ignored")
    model.play_from_beginning()
    let active_timer = model.timer
    expect(active_timer?.isValid == true && model.is_playing, "normal playback starts timer")
    model.songs = []
    expect(active_timer?.isValid == false, "empty library invalidates an active timer")
    expect(model.player == nil && model.timer == nil && !model.is_playing, "removing library stops playback")
  }

  static func point(_ degrees: Double) -> CGPoint {
    let radians = degrees * .pi / 180
    return CGPoint(x: 115 + sin(radians) * 100, y: 115 - cos(radians) * 100)
  }

  static func test_wheel() {
    var rotation = WheelRotation()
    expect(!rotation.update(location: point(10), diameter: 230).haptic, "wheel below haptic threshold")
    expect(rotation.update(location: point(20), diameter: 230).direction == nil, "wheel strict 20 threshold")
    expect(rotation.update(location: point(30), diameter: 230).direction == 1, "clockwise direction preserved")
    rotation.reset()
    expect(rotation.last_angle > 29 && rotation.counter == 0, "gesture end preserves prior angle")
    expect(rotation.update(location: point(15), diameter: 230).direction == nil, "reverse partial step")
    expect(rotation.update(location: point(0), diameter: 230).direction == -1, "counterclockwise direction preserved")
    expect(rotation.update(location: point(180), diameter: 230).direction == nil, "large jumps ignored")
  }

  static func layout(_ text: String, time: Double) -> MarqueeLayout {
    MarqueeLayout(text: text, text_width: 200, character_width: 8,
      container_width: 100, time: time, speed: 40, delay: 3, character_limit: 20)
  }

  static func test_marquee() {
    expect(!layout(String(repeating: "a", count: 20), time: 1).needs_scrolling, "Latin limit retained")
    let text = String(repeating: "a", count: 21)
    expect(layout(text, time: 1).offset == -40, "scroll speed retained")
    expect(layout(text, time: 6).offset == 0, "pause phase retained")
    expect(layout(text, time: 8.75).offset == 0, "cycle duration retained")
    expect(!layout(String(repeating: "中", count: 7), time: 1).needs_scrolling, "CJK limit retained")
    expect(layout(String(repeating: "中", count: 8), time: 1).needs_scrolling, "CJK scrolling retained")
    expect(abs(layout(text, time: 1).fade_fraction - 0.24) < 0.00001, "fade width retained")
    func classicTitle(width: CGFloat, time: Double) -> MarqueeLayout {
      MarqueeLayout(text: "没有超出显示范围", text_width: width, character_width: 15,
                    container_width: 154, time: time, speed: 40, delay: 3,
                    character_limit: 20, behavior: .overflowAfterPause)
    }
    expect(!classicTitle(width: 130, time: 5).needs_scrolling, "a title that fits stays still on Classic")
    expect(!classicTitle(width: 210, time: 2.99).is_scrolling, "long title starts with three readable seconds")
    expect(classicTitle(width: 210, time: 4).offset == -40, "then moves at the original speed")
    expect(classicTitle(width: 210, time: 9.25).offset == 0, "start of the title is visible on the next loop")
  }

  static func test_battery() {
    let low = BatteryPalette(level: 0.1, low_power: false)
    expect(low.base == Color.red, "low battery red")
    expect(BatteryPalette(level: 0.2, low_power: false).base == Color.green, "20 percent boundary retained")
    expect(BatteryPalette(level: 0.1, low_power: true).base == Color.yellow, "low-power priority retained")
    expect(low.stops.map(\.location) == [0, 0.25, 0.5, 0.75, 1], "gradient locations retained")
  }

  static func test_conversion() async {
    let fixture = (Bundle.main.resourceURL ?? Bundle.main.bundleURL).appendingPathComponent("fixture.flac")
    let output = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".m4a")
    let succeeded = await convert(input: fixture, output: output)
    expect(succeeded, "real FLAC conversion succeeds")
    let asset = AVURLAsset(url: output)
    let duration = try! await asset.load(.duration)
    expect(duration.seconds > 0.3 && duration.seconds < 1.5, "converted audio duration")
    let tracks = try! await asset.loadTracks(withMediaType: .audio)
    expect(tracks.count == 1, "converted audio track exists")
    let descriptions = try! await tracks[0].load(.formatDescriptions)
    let format = CMAudioFormatDescriptionGetStreamBasicDescription(descriptions[0])!.pointee
    expect(format.mFormatID == kAudioFormatAppleLossless, "output codec is ALAC")
    expect(format.mSampleRate == 44100 && format.mChannelsPerFrame == 2, "output remains stereo 44.1 kHz")
    let source24 = (Bundle.main.resourceURL ?? Bundle.main.bundleURL).appendingPathComponent("fixture24.flac")
    let output24 = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".m4a")
    let result24 = await convert(input: source24, output: output24)
    expect(result24, "24 bit FLAC conversion succeeds")
    let output_asset = AVURLAsset(url: output24)
    let output_tracks = try! await output_asset.loadTracks(withMediaType: .audio)
    let output_descriptions = try! await output_tracks[0].load(.formatDescriptions)
    let output_format = CMAudioFormatDescriptionGetStreamBasicDescription(output_descriptions[0])!.pointee
    expect([kAppleLosslessFormatFlag_24BitSourceData, kAppleLosslessFormatFlag_32BitSourceData].contains(output_format.mFormatFlags), "24 bit source precision retained")
    let invalid = (Bundle.main.resourceURL ?? Bundle.main.bundleURL).appendingPathComponent("missing.flac")
    let missing_result = await convert(input: invalid, output: output)
    expect(!missing_result, "missing input completes with failure")
    let existing_result = await convert(input: fixture, output: output)
    expect(!existing_result, "existing output completes with failure")
    let files = try! AudioConversionFiles.flac_files(in: (Bundle.main.resourceURL ?? Bundle.main.bundleURL))
    expect(files.contains(fixture), "FLAC discovery retains extension rule")
    expect(AudioConversionFiles.output_url(for: fixture).lastPathComponent == "fixture.m4a", "output naming retained")
  }

  static func convert(input: URL, output: URL) async -> Bool {
    await withCheckedContinuation { continuation in
      convert_flac_to_apple_lossless(input_url: input, output_url: output) { succeeded in
        continuation.resume(returning: succeeded)
      }
    }
  }
}
