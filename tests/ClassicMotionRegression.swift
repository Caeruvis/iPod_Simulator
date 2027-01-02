import Foundation

extension ReviewRegression {
  static func test_classic_motion() {
    let root = ClassicFrame(page: ClassicPage(state: .root))
    let music = ClassicFrame(page: ClassicPage(state: .music))
    let songs = ClassicFrame(page: ClassicPage(state: .songs))
    let playing = ClassicFrame(page: ClassicPage(state: .now_playing), layer: .seek)
    let cover = ClassicFrame(page: ClassicPage(state: .coverflow))

    func close(_ a: Double, _ b: Double) -> Bool { abs(a - b) < 0.0001 }

    let left = ClassicSlide(from: root, to: music, direction: .forward, now: 0)
    let old = left.position(of: .root, at: left.end / 2)
    let new = left.position(of: .music, at: left.end / 2)
    expect(old.left == -72 && new.left == 72 && old.preview == 0 && new.preview == 0,
           "only the left pane changes between split menus")
    let shuffle = ClassicFrame(page: ClassicPage(state: .shuffleSongs, cursor: 1))
    let choices = ClassicSlide(from: root, to: shuffle, direction: .forward, now: 0)
    let incoming = choices.position(of: .shuffleSongs, at: choices.end / 2)
    expect(shuffle.split && incoming.left == 72 && incoming.preview == 0 && choices.duration == left.duration,
           "Shuffle Songs uses the same left-pane slide and stationary preview as Music")
    let list = ClassicSlide(from: songs, to: music, direction: .backward, now: 0)
    let early = list.position(of: .music, at: list.end / 4)
    let late = list.position(of: .music, at: list.end * 0.75)
    expect(close(early.left + 144, early.full) && early.preview == 0,
           "the returning menu touches the departing list without a gap")
    expect(close(late.left, 0) && close(late.full, 216) && late.preview == 0,
           "the menu stops halfway and uncovers the stationary preview")
    let full = ClassicSlide(from: songs, to: playing, direction: .forward, now: 0)
    expect(full.from.page.state == .songs && full.to.layer == .seek, "view snapshots retain independent layers")
    let split = ClassicSlide(from: music, to: cover, direction: .forward, now: 0)
    let mid = split.position(of: .music, at: split.end / 2)
    expect(mid.left == -72 && mid.preview == 72 && mid.full == 0 && mid.coverInBackground,
           "the two panes expose an already centered Cover Flow")
    for move in [left, choices, list, full, split] {
      let reverse: ClassicNavigationDirection = move.direction == .forward ? .backward : .forward
      let matches = (0...20).allSatisfy { tick in
        let now = move.duration * Double(tick) / 20
        let back = ClassicSlide(from: move.to, to: move.from, direction: reverse, now: now, reversing: move)
        return [move.from, move.to].allSatisfy { frame in
          let a = move.position(of: frame.state, at: now)
          let b = back.position(of: frame.state, at: now)
          return close(a.left, b.left) && close(a.preview, b.preview) && close(a.full, b.full)
            && a.coverInBackground == b.coverInBackground
        }
      }
      expect(matches, "MENU reverses at the exact current offsets across the entire slide")
    }
    expect((0...100).allSatisfy { step in
      let time = full.end * Double(step) / 100
      return close(full.position(of: .songs, at: time).full + 288,
                   full.position(of: .now_playing, at: time).full)
    }, "full pages cover the LCD throughout the slide")

    let closed = cover.page
    var open = closed
    open.albumOpen = true
    let turn = ClassicCoverMotion(from: closed, to: open, now: 0, previous: nil)
    let interrupted = ClassicCoverMotion(from: open, to: closed, now: 0.145, previous: turn)
    let initial = turn.opening(at: 0.145)
    expect(close(initial, interrupted.opening(at: 0.145)) && initial > 0 && initial < 0.5,
           "MENU catches the still-visible front face")
    expect((0...60).allSatisfy { step in
      let angle = interrupted.opening(at: 0.145 + Double(step) / 120) * 180
      return !ClassicAlbumFace(angle: angle).showsTracks
    } && interrupted.opening(at: 0.30) == 0, "a cancelled early flip never shows the song list")
    expect((0...180).allSatisfy { angle in
      let face = ClassicAlbumFace(angle: Double(angle))
      return [-58.0, 0, 58.0].allSatisfy { abs(face.rotation(side: $0)) <= 90 }
        && face.showsTracks == (angle >= 90)
    }, "the visible side never shows mirrored text")
    let centers = (0...180).map { 96 + ClassicAlbumFace(angle: Double($0)).verticalOffset }
    expect(centers.first == 74 && centers.last == 96,
           "the front leaves room for its caption and the open track list is centered")
    expect(zip(centers, centers.dropFirst()).allSatisfy { $1 >= $0 && $1 - $0 < 0.2 },
           "the album moves continuously through the edge-on turn")
    var second = closed
    second.cursor = 1
    open.albumRow = 2
    let closing = ClassicCoverMotion(from: open, to: closed, now: 0, previous: nil)
    let scrollWhileClosing = ClassicCoverMotion(from: closed, to: second, now: 0.08, previous: closing)
    expect(scrollWhileClosing.turningAlbum == closed.cursor && scrollWhileClosing.closingRow == 2
           && scrollWhileClosing.opening(at: 0.1) > 0.5,
           "scrolling before a flip finishes does not put the old track list on the new album")
    var third = closed
    third.cursor = 2
    let firstMove = ClassicCoverMotion(from: closed, to: second, now: 0, previous: nil)
    let nextMove = ClassicCoverMotion(from: second, to: third, now: 0.1, previous: firstMove)
    expect(close(firstMove.position(at: 0.1), nextMove.position(at: 0.1)) && nextMove.position(at: 1) == 2,
           "fast browsing continues from the interpolated card rather than jumping an entire album")
  }

  @MainActor static func test_in_device_preferences() {
    let menu = MenuCase(defaults: nil)
    let vm = MusicPlayerViewModel(load_library: false)
    let prefs = AppPreferences(defaults: nil)
    func send(_ input: WheelInput) { menu.handle(input, player: vm, preferences: prefs) }
    func select(_ item: ClassicSetting) {
      let index = ClassicSetting.allCases.firstIndex(of: item)!
      send(.rotate(index - menu.selected_index)); send(.center)
    }
    send(.rotate(5)); send(.center)
    expect(menu.menu_state == .settings, "the external drawer is not required to reach Classic preferences")
    select(.library)
    expect(menu.showsLibrary && menu.menu_state == .settings && menu.page.firstVisible == 0,
           "media manager appears on the first page of device settings")
    menu.showsLibrary = false
    select(.finish); select(.appearance)
    expect(prefs.finish == .graphite && prefs.appearance == .light, "in-device case and appearance controls")
    select(.sounds); select(.voice); select(.haptics)
    expect(!prefs.sounds && !prefs.voiceOver && !prefs.haptics, "feedback settings share the active preferences")
    let first = menu.page.firstVisible
    send(.rotate(-2))
    expect(menu.page.firstVisible == first, "moving upward inside the viewport does not scroll the whole list")
    send(.menu)
    expect(menu.page.cursor == 5 && menu.page.firstVisible == 0, "root cursor and viewport restored")
    send(.rotate(-5)); send(.center); send(.rotate(8))
    expect(menu.selected_index == 8 && menu.page.firstVisible == 1, "ninth music option is reachable")
    send(.center); send(.menu)
    expect(menu.selected_index == 8 && menu.page.firstVisible == 1, "long menu selection and window restored")
  }
}
