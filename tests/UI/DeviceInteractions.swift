import XCTest

@MainActor
final class DeviceInteractions: XCTestCase {
    private let app = XCUIApplication()

    private func launch(_ device: String = "iPod Classic", testLibrary: Bool = false, dark: Bool = false, autoNext: Bool = false) {
        continueAfterFailure = false
        app.launchArguments = ["-app.device", device, "-app.sounds", "NO", "-app.voiceOver", "NO",
                               "-app.haptics", "NO", "-play.shuffle", "NO", "-play.repeat", "全部",
                               "-play.ratings", "{}",
                               "-classic.english", "NO", "-classic.extended", "NO"]
        if testLibrary { app.launchArguments.append("--test-merged-library") }
        if autoNext { app.launchArguments.append("--test-automatic-next") }
        if dark { app.launchArguments += ["-app.appearance", "深色"] }
        app.launch()
        XCTAssertTrue(element("app.settings").waitForExistence(timeout: 10))
    }

    private func element(_ identifier: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }

    private func pause(_ seconds: Double = 0.35) {
        RunLoop.current.run(until: Date().addingTimeInterval(seconds))
    }

    private func capture(_ name: String, from source: XCUIElement? = nil) {
        let shot = XCTAttachment(screenshot: (source ?? app).screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    private func require(_ identifier: String, _ expected: String? = nil, file: StaticString = #filePath,
                         line: UInt = #line) {
        let target = element(identifier)
        XCTAssertTrue(target.exists || target.waitForExistence(timeout: 4), "Missing \(identifier)", file: file, line: line)
        if let expected, target.label != expected {
            let match = NSPredicate(format: "label == %@", expected)
            let wait = XCTNSPredicateExpectation(predicate: match, object: target)
            XCTAssertEqual(XCTWaiter.wait(for: [wait], timeout: 3), .completed,
                           "Expected \(expected), got \(target.label)", file: file, line: line)
        }
    }

    private func tap(_ id: String) {
        require(id)
        element(id).tap()
    }

    private var wheel: XCUIElement { element("classic.wheel") }

    private func checkClassicDisplay(file: StaticString = #filePath, line: UInt = #line) {
        // Neither the reflection nor the scrolling title should extend the
        // accessibility frame past the LCD.
        let display = element("classic.display").frame
        let scale = wheel.frame.width / 230
        XCTAssertEqual(display.width, 288 * scale, accuracy: 2, file: file, line: line)
        XCTAssertEqual(display.height, 216 * scale, accuracy: 2, file: file, line: line)
    }

    private func press(_ x: Double = 0.5, _ y: Double = 0.5) {
        wheel.coordinate(withNormalizedOffset: CGVector(dx: x, dy: y)).tap()
    }

    private func menu() { press(0.5, 0.11) }

    private func rotate(_ steps: Int) {
        let sign = steps > 0 ? 1.0 : -1.0
        let origin = wheel.coordinate(withNormalizedOffset: CGVector(dx: 0.77, dy: 0.23))
        let destination = wheel.coordinate(withNormalizedOffset: CGVector(
            dx: 0.5 + 0.38 * sin((45 + sign * 30) * .pi / 180),
            dy: 0.5 - 0.38 * cos((45 + sign * 30) * .pi / 180)))
        for _ in 0 ..< abs(steps) {
            origin.press(forDuration: 0.10, thenDragTo: destination, withVelocity: .slow, thenHoldForDuration: 0.05)
        }
    }

    private func device(_ id: String) {
        tap("app.settings")
        tap("device." + id)
        pause()
    }

    func testClassicNavigation() {
        launch()
        require("classic.wheel")
        require("classic.title", "iPod")
        capture("classic-root")
        press()
        require("classic.title", "音乐")
        capture("classic-music")
        rotate(1)
        XCTAssertTrue(element("classic.row.1").isSelected)
        press()
        require("classic.title", "歌曲")
        #if MEDIA_FIXTURES
        capture("classic-songs")
        XCTAssertTrue(element("classic.row.0").label.contains("08-broken"))
        XCTAssertTrue(element("classic.row.1").label.contains("A long"))
        rotate(6)
        XCTAssertTrue(element("classic.row.6").isSelected)
        XCTAssertTrue(element("classic.row.6").label.contains("Second"))
        capture("classic-selection")
        press()
        require("classic.layer", "歌曲信息")
        require("classic.track", "Second")
        pause(1.3)
        capture("classic-second")
        require("classic.title", "正在播放")
        require("classic.playbackStatus", "正在播放")
        require("classic.artist", "Robin")
        require("classic.album", "Aster")
        require("classic.position", "7 / 8")
        checkClassicDisplay()
        let track = element("classic.track").frame
        let progress = element("classic.progress").frame
        let scale = wheel.frame.width / 230
        XCTAssertEqual(progress.width, 150 * scale, accuracy: 1)
        XCTAssertEqual(progress.height, 10 * scale, accuracy: 1)
        XCTAssertEqual(element("classic.elapsed").label.prefix(3), "00:")
        XCTAssertEqual(element("classic.remaining").label.prefix(4), "-01:")
        capture("lcd-song", from: element("classic.display"))
        press()
        require("classic.layer", "进度")
        press(0.5, 0.89)
        require("classic.playbackStatus", "已暂停")
        rotate(1)
        let elapsed = element("classic.elapsed").label
        XCTAssertGreaterThanOrEqual(Int(elapsed.split(separator: ":").last ?? "") ?? -1, 5)
        capture("classic-scrub")
        capture("lcd-seek", from: element("classic.display"))
        press()
        require("classic.layer", "随机播放")
        require("classic.shuffle", "关闭")
        rotate(1)
        require("classic.shuffle", "歌曲")
        capture("lcd-shuffle", from: element("classic.display"))
        rotate(1)
        require("classic.shuffle", "专辑")
        rotate(-2)
        require("classic.shuffle", "关闭")
        press()
        require("classic.layer", "评分")
        rotate(3)
        require("classic.rating", "3 / 5")
        capture("lcd-rating", from: element("classic.display"))
        press()
        require("classic.layer", "歌曲信息")
        require("classic.elapsed", elapsed)
        capture("lcd-rated", from: element("classic.display"))
        rotate(-1)
        require("classic.layer", "音量")
        let volume = element("classic.volume").label
        rotate(1)
        XCTAssertNotEqual(element("classic.volume").label, volume)
        let bar = element("classic.volume").frame
        XCTAssertEqual(bar.width, progress.width, accuracy: 1)
        XCTAssertEqual(bar.height, progress.height, accuracy: 1)
        XCTAssertEqual(bar.midX, progress.midX, accuracy: 1)
        XCTAssertEqual(bar.midY, progress.midY, accuracy: 1)
        XCTAssertEqual(element("classic.track").frame, track)
        capture("classic-volume")
        capture("lcd-volume", from: element("classic.display"))
        require("classic.layer", "歌曲信息")
        require("classic.elapsed", elapsed)
        press(0.5, 0.89)
        press(0.89, 0.5)
        require("classic.track", "Third")
        require("classic.layer", "歌曲信息")
        capture("classic-third")
        capture("lcd-missing", from: element("classic.display"))
        press()
        require("classic.layer", "进度")
        require("classic.track", "Third")
        menu()
        require("classic.title", "歌曲")
        XCTAssertTrue(element("classic.row.6").isSelected)
        capture("classic-return")
        #elseif EMPTY_FIXTURES
        require("classic.empty")
        rotate(1); rotate(-1); press(); press(0.5, 0.89)
        require("classic.title", "歌曲")
        capture("classic-empty")
        #endif
        menu()
        require("classic.title", "音乐")
        XCTAssertTrue(element("classic.row.1").isSelected)
        menu()
        require("classic.title", "iPod")
        XCTAssertTrue(element("classic.row.0").isSelected)
    }

    #if MEDIA_FIXTURES
    func testCoverFlowAndBadTrack() {
        launch()
        require("classic.wheel")
        press(); press()
        require("classic.title", "Cover Flow")
        require("classic.cover")
        if element("classic.cover").label != "Beryl" {
            for _ in 0..<4 {
                rotate(1)
                if element("classic.cover").label == "Beryl" { break }
            }
        }
        require("classic.cover", "Beryl")
        pause()
        capture("cover-front")
        press()
        pause(0.6)
        rotate(1)
        capture("cover-back")
        press()
        require("classic.track", "First")
        press()
        require("classic.layer", "进度")
        press(0.89, 0.5)
        require("classic.track", "Third")
        press()
        require("classic.layer", "进度")
        menu()
        require("classic.cover", "Beryl")
        XCTAssertEqual(element("classic.cover").value as? String, "歌曲 2")
        menu(); menu()
        require("classic.title", "音乐")
        rotate(1); press()
        require("classic.title", "歌曲")
        XCTAssertTrue(element("classic.row.0").isSelected)
        press()
        require("classic.error")
        capture("bad-file")
        rotate(1); press()
        require("classic.track", "A long scrolling track title for the small screen")
        pause(0.7)
        capture("marquee")
        menu(); menu(); menu()
        rotate(4); press()
        require("classic.layer", "歌曲信息")
        press(); require("classic.layer", "进度")
        require("classic.track", "A long scrolling track title for the small screen")
        menu()
        XCTAssertTrue(element("classic.row.4").isSelected)
    }

    func testShuffleHoldAndRelease() {
        launch("iPod Shuffle 4")
        require("shuffle.center")
        let modes = app.segmentedControls.firstMatch.buttons
        XCTAssertTrue(modes.element(boundBy: 1).waitForExistence(timeout: 4))
        modes.element(boundBy: 1).tap()
        tap("shuffle.center")
        element("shuffle.voice").press(forDuration: 0.73)
        require("shuffle.selection")
        XCTAssertFalse(app.staticTexts["语音键或下一首切换 · 中央键确认"].exists)
        capture("shuffle-list")
        tap("shuffle.next")
        require("shuffle.selection")
        tap("shuffle.previous")
        tap("shuffle.center")
        XCTAssertFalse(element("shuffle.selection").exists)
        element("shuffle.minus").press(forDuration: 0.82)
        require("shuffle.volume")
        capture("shuffle-volume")
        element("shuffle.center").press(forDuration: 2.23)
        require("shuffle.center", "已锁定")
        tap("shuffle.next")
        device("classic")
        rotate(4); press()
        require("classic.track", "First")
        device("shuffle")
        require("shuffle.center", "已锁定")
        element("shuffle.center").press(forDuration: 2.2)
        require("shuffle.center", "播放或暂停")
        tap("shuffle.next")
        device("classic")
        require("classic.track", "Second")
    }

    func testNanoTracksPhotosAndReturn() {
        launch("iPod nano 6")
        tap("nano.app.music")
        tap("nano.songs")
        tap("nano.track.1")
        require("nano.track.title", "Second")
        capture("nano-now-playing")
        tap("nano.forward.end.fill")
        require("nano.track.title", "Third")
        tap("nano.back"); tap("nano.back"); tap("nano.back")
        tap("nano.app.photos")
        tap("nano.photo.0")
        require("nano.photo.position", "1 / 5")
        let viewer = element("nano.viewer")
        require("nano.viewer")
        viewer.swipeLeft()
        require("nano.photo.position", "2 / 5")
        viewer.swipeRight()
        require("nano.photo.position", "1 / 5")
        viewer.swipeLeft()
        require("nano.photo.position", "2 / 5")
        capture("nano-photo-large")
        tap("nano.back")
        require("nano.photo.1")
        XCTAssertTrue(element("nano.photo.1").isSelected)
        capture("nano-photos")
        tap("nano.back")
        device("classic")
        rotate(4); press()
        require("classic.track", "Third")
    }
    #endif

    #if MEDIA_FIXTURES || EMPTY_FIXTURES
    func testMediaReturn() {
        launch()
        require("classic.wheel")
        rotate(1); press()
        require("classic.title", "视频")
        capture("classic-videos")
        rotate(1); rotate(-1); press()
        #if MEDIA_FIXTURES
        pause()
        capture("classic-video")
        menu()
        #endif
        require("classic.title", "视频")
        menu()
        rotate(1); press()
        require("classic.title", "照片")
        capture("classic-photos")
        rotate(1); rotate(-1); press()
        #if MEDIA_FIXTURES
        rotate(1)
        capture("classic-photo")
        menu()
        #endif
        require("classic.title", "照片")
        menu()
        require("classic.title", "iPod")
        XCTAssertTrue(element("classic.row.2").isSelected)
    }

    #endif

    func testDeviceSelectorAndNano() {
        launch()
        tap("app.settings")
        require("device.classic")
        require("device.shuffle")
        require("device.nano")
        XCTAssertTrue(element("device.nano").label.contains("iPod Nano"))
        XCTAssertTrue(element("device.classic").isSelected)
        XCTAssertTrue(app.staticTexts["选择设备风格"].exists)
        XCTAssertFalse(element("playlist.create").exists)
        XCTAssertFalse(element("app.done").exists)
        XCTAssertFalse(app.navigationBars.firstMatch.exists)
        pause(0.5)
        capture("app-settings")
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.08, dy: 0.5)).tap()
        pause(0.5)
        require("classic.wheel")
        XCTAssertFalse(element("device.classic").exists)
        tap("app.settings")
        tap("device.nano")
        require("nano.app.music")
        pause()
        capture("nano-home")
        require("nano.device")
        capture("nano-front", from: element("nano.device"))
        tap("nano.app.clock")
        require("nano.title", "时钟")
        capture("nano-clock")
        tap("nano.back")
        element("nano.app.clock").swipeLeft()
        require("nano.app.radio")
        XCTAssertFalse(element("nano.title").exists)
        capture("nano-page-two")
        tap("nano.app.radio")
        require("nano.title", "收音机")
        let frequency = element("nano.frequency").label
        tap("nano.radio.up")
        XCTAssertNotEqual(element("nano.frequency").label, frequency)
        let saved = element("nano.radio.save").value as? String
        tap("nano.radio.save")
        XCTAssertNotEqual(element("nano.radio.save").value as? String, saved)
        tap("nano.radio.play")
        XCTAssertEqual(element("nano.radio.play").value as? String, "播放中")
        capture("nano-fm")
        tap("nano.radio.play")
        XCTAssertEqual(element("nano.radio.play").value as? String, "已停止")
        tap("nano.back")
        require("nano.app.radio")
        tap("nano.app.fitness")
        require("nano.fitness.history")
        capture("nano-fitness")
        tap("nano.fitness.history")
        require("nano.title", "运动记录")
        tap("nano.back"); tap("nano.back")
        tap("nano.app.settings")
        let random = element("nano.settings.shuffle")
        require("nano.settings.shuffle")
        let shuffle = random.value as? String
        random.tap()
        XCTAssertNotEqual(random.value as? String, shuffle)
        random.tap()
        XCTAssertEqual(random.value as? String, shuffle)
        capture("nano-settings")
        tap("nano.back")
        element("nano.app.genius").swipeLeft()
        require("nano.app.memos")
        tap("nano.app.memos")
        require("nano.record")
        capture("nano-memos")
        device("shuffle")
        require("shuffle.center")
        capture("shuffle")
        device("nano")
        require("nano.record")
        tap("nano.back")
        require("nano.app.memos")
        device("classic")
        require("classic.wheel")
    }

    func testNanoTopControls() {
        launch("iPod nano 6")
        require("nano.app.music")
        for key in ["minus", "plus", "home"] {
            require("nano." + key)
            let button = element("nano." + key)
            XCTAssertTrue(button.isHittable)
            XCTAssertGreaterThanOrEqual(button.frame.width, 44)
            XCTAssertGreaterThanOrEqual(button.frame.height, 44)
        }
        tap("nano.minus")
        require("nano.volume")
        let quiet = element("nano.volume").value as? String ?? ""
        XCTAssertTrue(quiet.contains("%"), "Volume feedback: \(quiet)")
        tap("nano.plus")
        require("nano.volume")
        let louder = element("nano.volume").value as? String ?? ""
        XCTAssertEqual(Int(louder.dropLast()), Int(quiet.dropLast()).map { $0 + 5 })
        capture("nano-volume")
        tap("nano.home")
        XCTAssertFalse(element("nano.volume").exists)
        tap("nano.app.music")
        require("nano.title", "音乐")
        tap("nano.home")
        require("nano.app.music")
        element("nano.app.music").swipeLeft()
        require("nano.app.fitness")
        tap("nano.app.fitness")
        tap("nano.fitness.history")
        require("nano.title", "运动记录")
        tap("nano.home")
        require("nano.app.fitness")
        XCTAssertFalse(element("nano.title").exists)
        element("nano.app.fitness").swipeLeft()
        require("nano.app.memos")
        pause()
        capture("nano-page-three")
        element("nano.app.memos").swipeRight()
        require("nano.app.settings")
        if min(app.frame.width, app.frame.height) >= 700 {
            let original = XCUIDevice.shared.orientation
            defer {
                XCUIDevice.shared.orientation = original == .unknown ? .portrait : original
                pause(0.6)
            }
            XCUIDevice.shared.orientation = .landscapeLeft
            pause(0.7)
            XCTAssertGreaterThan(app.frame.width, app.frame.height)
            let shell = element("nano.device")
            XCTAssertTrue(app.frame.contains(shell.frame))
            XCTAssertEqual(shell.frame.midX, app.frame.midX, accuracy: 4)
            tap("nano.app.radio")
            tap("nano.home")
            require("nano.app.radio")
            capture("nano-landscape", from: shell)
        }
    }

    func testNanoFinishes() {
        launch("iPod nano 6", dark: true)
        require("nano.app.clock")
        element("nano.app.clock").swipeLeft()
        tap("nano.app.settings")
        let finish = element("nano.settings.finish")
        require("nano.settings.finish")
        let silver = finish.value as? String
        XCTAssertEqual(silver, "银色")
        for (expected, name) in [("石墨", "graphite"), ("海蓝", "blue"), ("玫红", "rose"), ("银色", "silver")] {
            finish.tap()
            XCTAssertEqual(finish.value as? String, expected)
            capture("nano-" + name)
        }
        tap("nano.home")
        require("nano.app.radio")
        XCTAssertFalse(element("nano.title").exists)
    }

    func testNanoWorldClockAndTimers() {
        launch("iPod nano 6")
        tap("nano.app.clock")
        let modes = app.segmentedControls.firstMatch.buttons
        modes.element(boundBy: 1).tap()
        require("nano.zone.Asia/Shanghai")
        require("nano.zone.Asia/Tokyo")
        XCTAssertNotEqual(element("nano.zone.Asia/Shanghai").label, element("nano.zone.Asia/Tokyo").label)
        capture("nano-world")
        modes.element(boundBy: 2).tap()
        tap("nano.stopwatch.toggle")
        tap("nano.back")
        tap("nano.app.clock")
        tap("nano.stopwatch.toggle")
        require("nano.stopwatch")
        XCTAssertFalse(element("nano.stopwatch").label.hasPrefix("0:00."))
        modes.element(boundBy: 3).tap()
        tap("nano.timer.less")
        require("nano.countdown", "0:01")
        tap("nano.timer.toggle")
        tap("nano.back")
        require("nano.alarm")
        capture("nano-alarm")
        tap("nano.alarm")
        require("nano.app.clock")
    }

    func testRootShufflePage() {
        launch()
        rotate(3)
        func rootRow() {
            require("classic.title", "iPod")
            let entry = element("classic.row.3")
            XCTAssertTrue(entry.isSelected)
            XCTAssertTrue(entry.label.contains("随机播放歌曲"))
            XCTAssertFalse(entry.label.contains("开启") || entry.label.contains("关闭"))
        }
        func openChoices(selected index: Int) {
            press()
            require("classic.title", "随机播放")
            let on = element("classic.row.0")
            let off = element("classic.row.1")
            require("classic.row.0", "开启")
            require("classic.row.1", "关闭")
            XCTAssertLessThan(on.frame.midY, off.frame.midY)
            XCTAssertFalse(element("classic.row.2").exists)
            XCTAssertTrue(element("classic.row.\(index)").isSelected)
            XCTAssertEqual(element("classic.row.\(index)").value as? String, "当前设置")
        }
        rootRow()
        capture("root-shuffle-entry")
        openChoices(selected: 1)
        capture("root-shuffle-off")
        rotate(-1)
        XCTAssertTrue(element("classic.row.0").isSelected)
        XCTAssertEqual(element("classic.row.1").value as? String, "当前设置")
        capture("root-shuffle-preview")
        menu()
        rootRow()
        openChoices(selected: 1)
        rotate(-1); press()
        require("classic.title", "随机播放")
        XCTAssertEqual(element("classic.row.0").value as? String, "当前设置")
        capture("root-shuffle-on")
        menu()
        rootRow()
        openChoices(selected: 0)
        rotate(1); press()
        menu()
        rootRow()
        openChoices(selected: 1)
        menu()
        rootRow()
    }

    #if MEDIA_FIXTURES
    func testNanoGeniusAndPodcast() {
        launch("iPod nano 6")
        element("nano.app.clock").swipeLeft()
        tap("nano.app.genius")
        require("nano.mix.Lee")
        capture("nano-genius")
        tap("nano.mix.Lee")
        require("nano.track.title")
        let first = element("nano.track.title").label
        XCTAssertTrue(["First", "Third"].contains(first))
        tap("nano.forward.end.fill")
        require("nano.track.title", first == "First" ? "Third" : "First")
        tap("nano.back"); tap("nano.back")
        element("nano.app.genius").swipeLeft()
        tap("nano.app.podcasts")
        tap("nano.group.Test Show")
        capture("nano-podcast")
        tap("nano.track.0")
        require("nano.track.title", "Episode One")
        pause(2.1)
        tap("nano.pause.fill")
        let mark = element("nano.elapsed").label
        XCTAssertNotEqual(mark, "0:00")
        tap("nano.back")
        tap("nano.track.1")
        require("nano.track.title", "Episode Two")
        tap("nano.back"); tap("nano.back"); tap("nano.back")
        tap("nano.app.podcasts")
        tap("nano.group.Test Show")
        tap("nano.track.0")
        require("nano.track.title", "Episode One")
        XCTAssertGreaterThanOrEqual(element("nano.elapsed").label, mark)
    }

    func testClassicLyricsAndLongTitle() {
        launch()
        press(); rotate(1); press()
        require("classic.title", "歌曲")
        rotate(1); press()
        require("classic.track", "A long scrolling track title for the small screen")
        pause(0.5)
        capture("lcd-long-title", from: element("classic.display"))
        pause(3.5)
        checkClassicDisplay()
        capture("lcd-title-moving", from: element("classic.display"))
        press(); press(); press()
        require("classic.layer", "评分")
        press()
        require("classic.layer", "歌词")
        XCTAssertTrue(app.staticTexts["Test line 01"].waitForExistence(timeout: 3))
        rotate(3)
        XCTAssertEqual(element("classic.layer").value as? String, "4 / 18")
        capture("lcd-lyrics", from: element("classic.display"))
        press()
        require("classic.layer", "歌曲信息")
        press(0.89, 0.5)
        require("classic.track", "Episode One")
        press(); press(); press(); press()
        require("classic.layer", "歌曲信息")
    }

    func testClassicRatingAndPreferences() {
        launch()
        rotate(5); press()
        require("classic.title", "设置")
        rotate(2); press()
        capture("classic-settings")
        menu(); press()
        require("classic.title", "设置")
        XCTAssertTrue(element("classic.row.0").label.contains("关闭"))
        XCTAssertTrue(element("classic.row.2").label.contains("开启"))
        rotate(2)
        XCTAssertTrue(element("classic.row.2").isSelected)
        press()
        XCTAssertTrue(element("classic.row.2").label.contains("关闭"))
        menu(); rotate(-5)
        press(); rotate(1); press(); rotate(5); press()
        require("classic.track", "First")
        wheel.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).press(forDuration: 0.65)
        require("classic.layer", "评分")
        rotate(2)
        require("classic.rating", "2 / 5")
        capture("classic-rating")
        press()
        require("classic.layer", "详情")
        capture("classic-details")
        press()
        require("classic.layer", "歌曲信息")
        press(0.89, 0.5)
        require("classic.track", "Second")
        wheel.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).press(forDuration: 0.65)
        require("classic.rating", "0 / 5")
    }

    func testAutoAdvanceAndOutput() {
        launch(testLibrary: true, autoNext: true)
        rotate(5); press(); rotate(7); press()
        tap("app.appleMusic")
        XCTAssertTrue(app.staticTexts["3 首 · 1 张专辑 · 0 个列表"].waitForExistence(timeout: 5))
        tap("app.done")
        menu(); rotate(-5); press(); rotate(1); press()
        require("classic.title", "歌曲")
        let firstRow = element("classic.row.0")
        capture("apple-sorted")
        XCTAssertTrue(firstRow.label.contains("One"), "First row: \(firstRow.label)")
        XCTAssertTrue(element("classic.row.1").label.contains("Three"))
        XCTAssertTrue(element("classic.row.2").label.contains("Two"))
        press()
        require("classic.track", "One")
        require("classic.position", "1 / 3")
        capture("auto-before", from: element("classic.display"))
        press()
        require("classic.layer", "进度")
        let next = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label == %@", "Three"),
                                             object: element("classic.track"))
        XCTAssertEqual(XCTWaiter.wait(for: [next], timeout: 7), .completed)
        require("classic.position", "2 / 3")
        require("classic.layer", "歌曲信息")
        capture("auto-after", from: element("classic.display"))
        let progress = element("classic.progress").frame
        rotate(1)
        require("music.output")
        XCTAssertEqual(element("music.output").value as? String, "50%")
        let bar = element("music.output").frame
        XCTAssertEqual(bar.width, progress.width, accuracy: 1)
        XCTAssertEqual(bar.midX, progress.midX, accuracy: 1)
        XCTAssertEqual(bar.midY, progress.midY, accuracy: 1)
        capture("lcd-apple-volume", from: element("classic.display"))
        capture("classic-apple-output")
        device("shuffle")
        XCTAssertFalse(app.staticTexts["请使用系统音量键"].exists)
        capture("shuffle-apple")
        tap("shuffle.minus")
        require("music.output")
        XCTAssertEqual(element("music.output").value as? String, "45%")
        device("nano")
        tap("nano.plus")
        require("music.output")
        XCTAssertEqual(element("music.output").value as? String, "50%")
        tap("nano.minus")
        XCTAssertEqual(element("music.output").value as? String, "45%")
        capture("nano-apple-output")
    }

    func testMergedMusicLibrary() {
        launch(testLibrary: true)
        rotate(5); press()
        require("classic.title", "设置")
        rotate(7); press()
        tap("app.appleMusic")
        XCTAssertTrue(app.staticTexts["3 首 · 1 张专辑 · 0 个列表"].waitForExistence(timeout: 5))
        capture("library-merged")
        tap("app.done")
        menu(); rotate(-5); press(); press()
        require("classic.cover", "Shared")
        rotate(1)
        require("classic.cover", "Shared")
        capture("library-single-cover")
        press(); rotate(1)
        XCTAssertEqual(element("classic.cover").value as? String, "歌曲 2")
        capture("library-album-tracks")
        press()
        require("classic.track", "Two")
        press(0.89, 0.5)
        require("classic.track", "Three")
        menu()
        require("classic.cover", "Shared")
        XCTAssertEqual(element("classic.cover").value as? String, "歌曲 2")
    }

    func testUserPlaylistAndPausedHandoff() {
        launch()
        press(); rotate(1); press(); rotate(6); press()
        require("classic.track", "Second")
        press(0.5, 0.89)
        press(); rotate(1)
        require("classic.layer", "进度")
        let position = element("classic.elapsed").label
        device("shuffle")
        let repeatButton = app.segmentedControls.firstMatch.buttons.element(boundBy: 1)
        XCTAssertTrue(repeatButton.isSelected)
        device("classic")
        require("classic.track", "Second")
        require("classic.layer", "进度")
        require("classic.elapsed", position)

        menu(); menu(); menu()
        require("classic.title", "iPod")
        rotate(5); press()
        require("classic.title", "设置")
        rotate(7)
        XCTAssertTrue(element("classic.row.7").isSelected)
        capture("classic-library-row")
        press()
        require("app.done")
        capture("classic-library")
        let create = element("playlist.create")
        for _ in 0..<4 where !create.isHittable { app.swipeUp() }
        tap("playlist.create")
        tap("playlist.title")
        element("playlist.title").typeText("Pair")
        tap("playlist.select.2"); tap("playlist.select.1")
        capture("playlist-editor")
        tap("playlist.save")
        tap("app.done")
        require("classic.title", "设置")
        XCTAssertTrue(element("classic.row.7").isSelected)
        menu(); rotate(-1); press()
        require("classic.track", "Second")
        device("shuffle")
        element("shuffle.voice").press(forDuration: 0.7)
        require("shuffle.selection")
        tap("shuffle.next")
        XCTAssertEqual(element("shuffle.selection").value as? String, "Pair")
        capture("shuffle-pair")
        tap("shuffle.center")
        device("classic")
        require("classic.track", "Third")
        require("classic.layer", "歌曲信息")
        press(0.89, 0.5)
        require("classic.track", "Second")
        press(0.89, 0.5)
        require("classic.track", "Third")
    }
    #endif
}
