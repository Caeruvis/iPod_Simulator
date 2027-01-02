import Foundation
import MusicKit

extension ReviewRegression {
  @MainActor static func test_library_albums() async {
    let tracks = LibraryFixtures.tracks()
    let urls = tracks.compactMap { $0.artwork?.url(width: 100, height: 100) }
    expect(Set(urls).count == 4, "fixture uses unique MusicKit artwork URLs and one missing cover")
    let album = AppleMusicService.AlbumInfo(id: "release-a", title: "Shared", artist: "Robin", artwork: nil)
    let other = AppleMusicService.AlbumInfo(id: "release-b", title: "Shared", artist: "Robin", artwork: nil)
    let third = AppleMusicService.AlbumInfo(id: "release-c", title: "Shared", artist: "Lee", artwork: nil)
    let lookup = [tracks[0].id: album, tracks[1].id: album, tracks[2].id: album,
                  tracks[3].id: other, tracks[4].id: third]
    let songs = AppleMusicService.mapLibrary(tracks, albums: lookup)
    let groups = AlbumGrouping.make_albums(from: songs)
    expect(groups.count == 3, "different releases with identical titles keep their own covers")
    let merged = groups.first { $0.song_indices.contains(1) }!
    expect(merged.song_indices == [2, 1, 0], "one album for guest vocals, distinct artwork and multiple discs")
    expect(merged.artist == "Robin", "the album artist comes from the library album")
    expect(merged.artworkIndex == 1, "cover falls back to the first available track image")
    expect(songs[1].artist == "Guest" && songs[1].albumArtist == "Robin",
           "the song artist is still available in the Artists menu")
    expect(songs.compactMap(\.musicItem).map(\.id) == tracks.map(\.id), "source order and IDs are unchanged")
    let fallback = AppleMusicService.mapLibrary([tracks[0], tracks[2], tracks[4]], albums: [:])
    let byTitle = AlbumGrouping.make_albums(from: fallback)
    expect(byTitle.count == 2 && byTitle.contains { $0.song_indices == [1, 0] },
           "missing album relationships ignore per-track artwork but retain artist distinctions")
    let partial = AppleMusicService.mapLibrary([tracks[0], tracks[2]], albums: [tracks[0].id: album])
    expect(AlbumGrouping.make_albums(from: partial).count == 1, "a playlist-only track matches a unique release")
    let ambiguous = AppleMusicService.mapLibrary([tracks[0], tracks[2], tracks[3]],
                                                albums: [tracks[0].id: album, tracks[3].id: other])
    expect(AlbumGrouping.make_albums(from: ambiguous).count == 3, "never guess between same-name editions")

    let service = TestMusicService()
    service.authorization = .authorized
    let list = TrackGroup(id: "apple/list", name: "Saved order", indices: [0, 3, 2, 0])
    service.response = LibrarySnapshot(songs: songs, playlists: [list])
    let vm = MusicPlayerViewModel(load_library: false, service: service)
    vm.load(.appleMusic)
    await vm.waitForLibrary()
    expect(vm.source == .appleMusic && vm.albums.count == 3 && vm.albumArtworkIndices.count == 3,
           "authorized library has one thumbnail and one card per album")
    expect(vm.groups(.albums).map(\.indices) == vm.albums.map(\.song_indices),
           "Albums and Cover Flow share one grouping")
    expect(vm.playlists == [list], "album sorting leaves saved order and repeated playlist entries alone")
    let menu = MenuCase(defaults: nil)
    func send(_ input: WheelInput) { menu.handle(input, player: vm) }
    let slot = vm.albums.firstIndex { $0.song_indices == [2, 1, 0] }!
    send(.center); send(.center); send(.rotate(slot)); send(.center); send(.rotate(1)); send(.center)
    await vm.waitForPlayback()
    expect(service.prepared == ["One", "Two", "Three"] && service.state.position == 1,
           "opening a merged album queues the whole release at the selected track")
    expect(vm.current_song?.name == "Two", "the wheel plays the guest track")
    send(.next)
    await vm.waitForPlayback()
    expect(vm.current_song?.name == "Three", "next crosses the disc boundary without leaving the album")
    send(.menu)
    expect(menu.page.albumOpen && menu.page.cursor == slot && menu.page.albumRow == 1,
           "MENU restores the merged card and chosen row")
    vm.pause()
    await test_library_cache(service.response)
  }
}
