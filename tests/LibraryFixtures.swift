import Foundation
import MusicKit
import UIKit
import Photos

@MainActor final class TestOutputVolume: OutputVolume {
  var level: Float? = 0.45
  var updates: [Float] = []
  @discardableResult func setLevel(_ value: Float) -> Bool {
    guard level != nil else { return false }
    updates.append(value)
    level = value
    return true
  }
}

@MainActor final class TestPhotos: PhotoSource {
  var status: PHAuthorizationStatus = .notDetermined
  var response: PHAuthorizationStatus = .denied
  var index = PhotoIndex()
  var reads = 0
  var requests = 0
  var changed: (@MainActor () -> Void)?
  var delay = Duration.zero
  func request() async -> PHAuthorizationStatus {
    requests += 1
    status = response
    return status
  }
  func observe(_ handler: (@MainActor () -> Void)?) { changed = handler }
  func assets() async -> PhotoIndex {
    reads += 1
    let result = index
    try? await Task.sleep(for: delay)
    return result
  }
}

/// No account, network or library permission is needed in the simulator.
@MainActor
final class TestMusicService: PersonalMusic {
  var authorization: MusicAuthorization.Status = .notDetermined
  var response = LibrarySnapshot()
  var permissionResult: MusicAuthorization.Status = .denied
  var fail = false
  var delay: Duration = .zero
  var state = MusicSnapshot(time: 0, playing: false)
  var prepared: [String] = []
  var repeatMode: RepeatMode?
  var shuffle = false
  var playbackChanged: (@MainActor () -> Void)?
  var albumOrder: [Int]?
  var requests = 0
  var reads = 0
  var beforeRead: (@MainActor () async -> Void)?
  func requestAccess() async -> MusicAuthorization.Status {
    requests += 1
    authorization = permissionResult
    return authorization
  }
  func library() async throws -> LibrarySnapshot {
    reads += 1
    await beforeRead?()
    if fail { throw MusicError.library }
    try await Task.sleep(for: delay)
    return response
  }
  func setModes(shuffle: Bool, repeatMode: RepeatMode, albumOrder: [Int]?) {
    self.albumOrder = albumOrder
    self.shuffle = shuffle
    self.repeatMode = repeatMode
  }
  func prepare(_ songs: [Song], startingAt offset: Int) async throws {
    try await Task.sleep(for: delay)
    if fail { throw MusicError.unavailable }
    prepared = songs.map(\.name)
    state = MusicSnapshot(position: offset, time: 0, playing: false)
  }
  var automaticNext = false
  var advanceTask: Task<Void, Never>?
  func play() async throws {
    state.playing = true
    if automaticNext {
      advanceTask?.cancel()
      advanceTask = Task { [weak self] in
        try? await Task.sleep(for: .milliseconds(3400))
        guard !Task.isCancelled, let self, self.state.playing else { return }
        self.state.position = ((self.state.position ?? 0) + 1) % self.prepared.count
        self.state.time = 0
        self.playbackChanged?()
      }
    }
  }
  func pause() { state.playing = false }
  func stop() { advanceTask?.cancel(); state = MusicSnapshot(time: 0, playing: false) }
  func seek(_ seconds: TimeInterval) { state.time = seconds }
  func snapshot() -> MusicSnapshot { state }
}

@MainActor
enum LibraryFixtures {
  // Exercise the real MusicKit types with local metadata. No media or account is accessed.
  static func librarySong(_ id: String, _ title: String, _ performer: String,
                          _ disc: Int, _ number: Int, artwork: Bool = true) -> MusicKit.Song {
    var fields: [String: Any] = [
      "name": title, "artistName": performer, "albumName": "Shared",
      "genreNames": ["Test"], "durationInMillis": 60000,
      "trackNumber": number, "discNumber": disc
    ]
    if artwork {
      fields["artwork"] = [
        "url": "https://example.invalid/\(id)/{w}x{h}.png", "width": 400, "height": 400
      ]
    }
    let data = try! JSONSerialization.data(withJSONObject: [
      "id": id, "type": "library-songs", "attributes": fields
    ])
    return try! JSONDecoder().decode(MusicKit.Song.self, from: data)
  }

  static func tracks() -> [MusicKit.Song] {
    [
      librarySong("A3", "Three", "Robin", 2, 1),
      librarySong("A2", "Two", "Guest", 1, 2),
      librarySong("A1", "One", "Robin", 1, 1, artwork: false),
      librarySong("B1", "Other Edition", "Robin", 1, 1),
      librarySong("C1", "Another Artist", "Lee", 1, 1)
    ]
  }

  // The UI runner copies this file only into its disposable app target.
  static func makePlayer() -> MusicPlayerViewModel {
    let args = ProcessInfo.processInfo.arguments
    let photos = TestPhotos()
    let volume = TestOutputVolume()
    guard args.contains("--test-merged-library") else {
      return MusicPlayerViewModel(load_library: true, defaults: .standard, systemVolume: volume, photos: photos)
    }
    let service = TestMusicService()
    service.permissionResult = .authorized
    service.automaticNext = args.contains("--test-automatic-next")
    let inputs = Array(tracks().prefix(3))
    let album = AppleMusicService.AlbumInfo(id: "release-a", title: "Shared", artist: "Robin", artwork: nil)
    let lookup = Dictionary(uniqueKeysWithValues: inputs.map { ($0.id, album) })
    var songs = AppleMusicService.mapLibrary(inputs, albums: lookup)
    // Supply local bitmaps so ArtworkImage never requests a URL.
    for index in songs.indices where songs[index].hasArtwork {
      let image = UIImage(named: "test-\(index + 1).png")
      precondition(image != nil)
      songs[index].artwork = image
    }
    service.response = LibrarySnapshot(songs: songs)
    return MusicPlayerViewModel(load_library: true, service: service, systemVolume: volume, photos: photos)
  }
}
