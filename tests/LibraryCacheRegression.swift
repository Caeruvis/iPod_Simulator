import Foundation
import MusicKit

extension ReviewRegression {
  @MainActor static func test_library_cache(_ library: LibrarySnapshot) async {
    let suite = "cache-tests-" + UUID().uuidString
    let defaults = UserDefaults(suiteName: suite)!
    let root = FileManager.default.temporaryDirectory.appending(path: suite)
    let media = LocalMedia(bundle: root, documents: root.appending(path: "Media"))
    let cacheURL = root.appending(path: "library.json")
    let image = root.appending(path: "photo.jpg")
    let movie = media.documents.appending(path: MediaKind.video.rawValue).appending(path: "video.mov")
    try! FileManager.default.createDirectory(at: movie.deletingLastPathComponent(), withIntermediateDirectories: true)
    try! Data().write(to: image)
    try! Data().write(to: movie)
    defer {
      defaults.removePersistentDomain(forName: suite)
      try? FileManager.default.removeItem(at: root)
    }
    let service = TestMusicService()
    service.authorization = .authorized
    service.response = library
    func launch() -> MusicPlayerViewModel {
      MusicPlayerViewModel(load_library: true, defaults: defaults, media: media, service: service,
                           systemVolume: TestOutputVolume(), photos: TestPhotos(), cache: AppleMusicCache(url: cacheURL))
    }

    var vm = launch()
    await vm.waitForLibrary()
    expect(vm.source == .local && service.reads == 0, "first launch stays local even with permission")
    service.fail = true
    vm.load(.appleMusic)
    await vm.waitForLibrary()
    service.fail = false
    vm = launch()
    await vm.waitForLibrary()
    expect(vm.source == .local && service.reads == 1, "failed first read leaves the saved source alone")
    vm.load(.appleMusic)
    await vm.waitForLibrary()
    expect(FileManager.default.fileExists(atPath: cacheURL.path), "successful read writes a disk cache")

    // Inspect the state inside the fake read, before it can hand back fresh data.
    var revision: Int?
    vm = launch()
    service.beforeRead = { [weak vm] in
      guard let vm else { fatalError("missing player") }
      expect(vm.source == .appleMusic && vm.libraryState == .ready, "authorized cache is ready before refresh")
      expect(vm.songs.map(\.id) == library.songs.map(\.id) && vm.playlists == library.playlists,
             "cached song identity and repeated playlist entries survive launch")
      expect(vm.albums.count == 3 && vm.songs.first?.musicArtwork != nil, "cached releases and artwork")
      revision = vm.libraryRevision
    }
    await vm.waitForLibrary()
    service.beforeRead = nil
    expect(revision == vm.libraryRevision, "unchanged refresh leaves active menus alone")
    expect(vm.pictures.map(\.title) == ["photo"] && vm.videos.map(\.title) == ["video"],
           "Apple Music startup retains local media")
    let reads = service.reads
    vm.checkAuthorization()
    await vm.waitForLibrary()
    expect(service.reads == reads, "foreground permission check does not refresh the library")

    let updated = LibrarySnapshot(songs: Array(library.songs.suffix(1)))
    service.response = updated
    vm = launch()
    service.beforeRead = { [weak vm] in
      guard let vm else { fatalError("missing player") }
      vm.play(library.playlists[0], position: 1)
      await vm.waitForPlayback()
      vm.seek(to: 9)
    }
    await vm.waitForLibrary()
    service.beforeRead = nil
    expect(vm.is_playing && service.state.playing && vm.queue.group == library.playlists[0] &&
           vm.current_song?.id == library.songs[3].id && vm.current_time == 9,
           "late refresh never remaps or interrupts playback started from cache")
    vm.pause()
    service.fail = true
    vm = launch()
    await vm.waitForLibrary()
    expect(vm.libraryState == .ready && vm.songs.map(\.id) == updated.songs.map(\.id) && vm.playlists.isEmpty,
           "new data was saved during playback and remains visible after a failed refresh")
    service.fail = false
    service.response = library
    vm = launch()
    await vm.waitForLibrary()
    expect(vm.playlists == library.playlists, "an idle player adopts the refreshed library")

    service.response = updated
    service.response.warning = "Missing playlist"
    vm = launch()
    await vm.waitForLibrary()
    expect(vm.playlists == library.playlists && vm.notice != nil, "partial refresh keeps the complete snapshot")
    vm.retry()
    await vm.waitForLibrary()
    expect(vm.songs.count == 1 && vm.notice != nil, "manual retry can inspect the readable portion")
    service.fail = true
    vm = launch()
    await vm.waitForLibrary()
    expect(vm.playlists == library.playlists, "partial reads do not overwrite a complete disk cache")

    service.fail = false
    service.response = library
    try! Data("invalid".utf8).write(to: cacheURL)
    vm = launch()
    await vm.waitForLibrary()
    expect(vm.libraryState == .ready && vm.playlists == library.playlists, "corrupt cache recovers from MusicKit")

    // Switching sources while MusicKit is still responding must win.
    vm = launch()
    service.beforeRead = { [weak vm] in vm?.load_songs() }
    await vm.waitForLibrary()
    service.beforeRead = nil
    await vm.waitForLibrary()
    expect(vm.source == .local && vm.songs.isEmpty, "late Apple Music result cannot replace a local selection")
    let localReads = service.reads
    vm = launch()
    await vm.waitForLibrary()
    expect(vm.source == .local && service.reads == localReads, "explicit local selection survives launch")
    vm.load(.appleMusic)
    await vm.waitForLibrary()
    service.response = LibrarySnapshot()
    vm = launch()
    await vm.waitForLibrary()
    expect(vm.libraryState == .empty && !FileManager.default.fileExists(atPath: cacheURL.path),
           "a successful empty read removes stale cached tracks")
    service.response = library
    vm.retry()
    await vm.waitForLibrary()
    let authorizedReads = service.reads
    service.authorization = .notDetermined
    vm = launch()
    await vm.waitForLibrary()
    expect(vm.source == .local && vm.songs.isEmpty && service.requests == 0 && service.reads == authorizedReads,
           "no prompting, reading or showing cached songs without permission")
    expect(!FileManager.default.fileExists(atPath: cacheURL.path), "lost permission purges the cached library")
  }
}
