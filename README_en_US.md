<img align="right" width="76" alt="" src="iPod%20Simulator/Assets.xcassets/AppIcon.appiconset/iPod%20Simulator-iOS-Default-1024x1024@1x.png">

# iPod Simulator

**[English](README_en_US.md)** · [简体中文](README_zh_CN.md)

Turn the click wheel to browse albums in **Cover Flow**, pick a song, then switch to **iPod shuffle** and press VoiceOver to hear the title and artist. **iPod Simulator** is a SwiftUI music player for iPhone, iPad, and Mac. The models share a player, so you can switch controls mid-song.

## Choose a branch

| Branch | Models | How to add music |
| --- | --- | --- |
| [`main`](https://github.com/Caeruvis/iPod_Simulator/tree/main) · default | iPod classic and iPod shuffle (4th generation) | Add your own tracks to the app target in Xcode before building. |
| [`codex/ipod-classic-shuffle-nano`](https://github.com/Caeruvis/iPod_Simulator/tree/codex/ipod-classic-shuffle-nano) · development | Both models plus iPod nano (6th generation) | Import files in the app or connect your personal Apple Music library. |

## Play your first song

Open [iPod Simulator.xcodeproj](iPod%20Simulator.xcodeproj) in **Xcode** and select the **iPod Simulator** scheme. Choose an iOS simulator, a signed iPhone or iPad, or **My Mac (Mac Catalyst)**. Both branches target iOS and iPadOS **18** or later. The app includes sound effects. Add your own songs using the steps for your branch.

### Main branch

1. Drag an **MP3** or **M4A** into the `iPod Simulator` group in Xcode. Select the app target under **Target Membership**. The [music loader](iPod%20Simulator/Models/MusicPlayerFunction.swift) scans the top level of the built app’s resources.
2. Press **⌘R**. On Classic, drag around the wheel to highlight **音乐** (Music). Press the center button, select **歌曲** (Songs), then press the center button on a track.
3. Press **MENU** to go back. Try **音乐 → Cover Flow** to browse by album. You can also bundle photos and videos and open them from **照片** (Photos) or **视频** (Videos).

If the wheel keeps showing **正在载入...** (Loading), check that at least one song is in **Build Phases → Copy Bundle Resources** and rebuild. A file inside a nested folder in the app bundle will be skipped.

### Development branch

For a fresh checkout with file import and nano, run the following command.

```sh
git clone --branch codex/ipod-classic-shuffle-nano https://github.com/Caeruvis/iPod_Simulator.git
```

1. Open the project in **Xcode 26.3** or a compatible version and press **⌘R**. The project uses Swift 6 language mode and [isolated deinitializers](https://github.com/swiftlang/swift-evolution/blob/main/proposals/0371-isolated-synchronous-deinit.md). The Mac Catalyst target requires macOS **15** or later.
2. Classic opens in Chinese. To use English menus, turn the wheel to **设置** (Settings), press the center button, select **语言** (Language), then press the center button again. The model picker, media sheet, and nano still use Chinese labels.
3. In Classic, open **Settings → Library & Media** (设置 → 曲库与媒体). Choose **从文件导入 → 音乐** (Import from Files → Music), select one or more songs, then tap **完成** (Done).
4. Press **MENU** to return to the main menu. Open **Music → Songs** and press the center button on a track.

## Switch models

Tap the gear in the upper-right corner and choose a model under **选择设备风格** (Choose Device Style). If the drawer stays open, tap outside it. The model names below link to Apple’s original hardware guides.

| Model | Browse and play | Other controls |
| --- | --- | --- |
| [iPod classic](https://cdsassets.apple.com/live/6GJYWVAV/user/ma1195_ipod_classic_160gb_user_guide.pdf) | Turn the wheel to highlight an item. Press the center to select it and **MENU** to go back. | Left and right change tracks. The bottom button plays or pauses. |
| [iPod shuffle · 4th gen](https://cdsassets.apple.com/live/6GJYWVAV/user/ma1550_ipod_shuffle_2015_user_guide.pdf) | If the switch is at **OFF**, choose shuffle or repeat all. Press the center to play or pause. Use **+** and **−** for volume. | Hold the center for **2 seconds** to lock or unlock. Press VoiceOver once for the title and artist, twice for battery level. |
| [iPod nano · 6th gen](https://support.apple.com/en-us/docs/ipod/133018) · development | Swipe between Home screens and tap an icon. Use the top buttons for volume. | Swipe right to go back. Hold the title bar or tap the long top-right button to return Home. |

## Development branch guide

<details>
<summary><strong>Local files, playlists, photos, and videos</strong></summary>

Open **Classic → Settings → Library & Media**. Select **从文件导入** and choose music, audiobooks, podcasts, photos, or videos. Common formats include MP3, M4A, M4B, WAV, FLAC, JPEG, PNG, HEIC, MP4, and MOV. Playback depends on the system decoder and the file’s contents.

- **Importing audio stops playback and switches to the local library.** The app copies files to `Documents/Media/` and numbers duplicate filenames. Importing photos or videos keeps the current music source. To retry a library scan, tap **重新读取当前曲库**.
- Once the local library contains songs, tap **新建本地播放列表** (New Local Playlist). Enter a name, tap songs in order, then tap **保存** (Save). The numbers show playback order. Playlists, ratings, and podcast and audiobook positions stay on this device.
- Open **Photos** on Classic or nano, or **Videos** on Classic, to request access to the system photo library. You can also open **照片与视频 → 允许访问系统照片** in the media sheet. Choose full or limited access, or keep using imported files without granting access.
- Imported items appear first, followed by permitted, nonhidden system items, newest first. The app reads the photo library without writing to it. Use **照片与视频** to refresh or change the selection. Items stored only in iCloud may need a connection.

</details>

<details>
<summary><strong>Apple Music setup and volume</strong></summary>

1. Select your signing team and set the bundle identifier for your device. [Enable MusicKit for the matching App ID](https://developer.apple.com/help/account/services/musickit/).
2. In **Classic → Settings → Library & Media**, tap **授权并读取 Apple Music** (Authorize and Load Apple Music). If access is already granted, choose **使用 Apple Music 个人曲库**. Switch back with **切换到本地曲库**.
3. Browse your personal library. [MusicLibraryRequest](https://developer.apple.com/documentation/musickit/musiclibraryrequest) reads library items and [ApplicationMusicPlayer](https://developer.apple.com/documentation/musickit/applicationmusicplayer) plays them. Search across the full Apple Music catalog is outside the app’s scope.

The app remembers your last music source. With Apple Music access, it shows cached songs, albums, and playlists while it checks for changes. If you've already started playback, the updated library appears on the next launch or when you tap **重新读取当前曲库**. Revoking access clears the cache and switches back to local files.

**Apple Music volume changes the system output**, including other audio on that output. Local playback has its own volume and limit. On physical iPhones and iPads the app uses [MPVolumeView](https://developer.apple.com/documentation/mediaplayer/mpvolumeview). On Mac it uses Core Audio. For fixed-volume outputs or the iOS Simulator, use the host or external device’s controls.

Cover Flow and Albums group Apple Music tracks by library album ID, then by title and album artist when the ID is missing. Multiple editions with identical tags may appear together. Within Apple Music albums, tracks follow disc and track numbers. Local albums keep scan order and playlists keep their own order.

</details>

<details>
<summary><strong>Classic · Now Playing, shuffle, and ratings</strong></summary>

- **Music → Songs** sorts titles using the current locale, with numbers in numeric order. Ties use the artist, then the original order. Choosing a track starts a queue in the displayed order. In **Cover Flow**, press the center once to open an album, then select a track.
- **Shuffle Songs** shows a checkmark beside the active setting. Move the highlight to **On** or **Off** and press the center to confirm. The song, position, and play or pause state stay the same.
- On **Now Playing**, turn the wheel for volume in **5%** steps. The time display returns after **2 seconds**. The title starts scrolling after **3 seconds** if it does not fit. Missing artwork uses a double-note icon.
- Press the center to cycle through **Scrub → Shuffle → Rating → Lyrics → Details → Song**. Scrub moves **5 seconds** per step. Lyrics appear for local tracks with embedded lyrics. To include Details, enable **Settings → Rating & Details**. Hold the center for **0.5 seconds**, then turn the wheel to rate the song from **0 to 5 stars**.
- **Settings** also controls repeat, local volume limit, simulated backlight, finish, appearance, haptics, button sounds, and Shuffle VoiceOver. EQ displays preset names only. System **Reduce Motion** skips page transitions.

</details>

<details>
<summary><strong>Shuffle · VoiceOver, playlists, and long presses</strong></summary>

- Hold **VoiceOver** for **0.5 seconds** to hear the current playlist. Press VoiceOver or Next to move forward, Previous to move back, and the center button to confirm.
- After the full name is spoken and the buttons are released, **2 seconds** of inactivity closes the picker and keeps the current queue. With speech off, the timer starts on release. Mixed-language titles use the voices installed on the device.
- Hold Previous or Next for **0.45 seconds** to scan. Steps grow from **2 to 10 seconds**. Scanning stops at the beginning of a track or when the track changes. Press Previous once after **10 seconds** of playback to restart the song.
- Hold **+** or **−** for repeated **5%** steps. With sounds enabled, each change plays a cue. Shuffle has no volume bar. VoiceOver lowers local music temporarily and restores the latest volume afterward.
- Locking leaves playback unchanged. The top switch remains available. **OFF** stops announcements and pauses playback, fading out local music. Moving off a button or switching models cancels the gesture.

</details>

<details>
<summary><strong>nano · Home screen, playback, and apps</strong></summary>

Swipe between large icons or select **设置 → 通用 → 主屏幕 → 小图标** (Settings → General → Home Screen → Small Icons) for four icons per page. Hold an icon to rearrange it, drag it to an edge to change pages, then hold again or tap the top-right button to save. Twist with two fingers to rotate the display in **90°** steps.

| Apps | What to try |
| --- | --- |
| Music and Now Playing | Drag the list index, tap the title to jump to the top, or swipe left on a long name. Tap artwork to show controls. Swipe left for progress and embedded lyrics. Drag upward while scrubbing for finer control. Tap Previous once to restart or twice quickly to go back a track. |
| Radio and Fitness | Drag the tuner or swipe left to pause and replay. **Simulated FM** uses local noise on a **15-minute** timeline. Fitness uses [Core Motion](https://developer.apple.com/documentation/coremotion/cmpedometer) on supported devices with permission. |
| Clock and Photos | Tap the clock face, then use the arrows to change styles or tap the number between them to open World Clock. Swipe for the stopwatch and timer. In Photos, swipe between pictures, double-tap to zoom, or start a slideshow. |
| Podcasts and Voice Memos | Resume local episodes. With microphone permission, record, play, and delete memos stored in `Documents/Voice Memos/`. |
| Settings and Genius Mixes | Change playback and case color. Swipe between mixes and tap the center to play. **Simulated Genius** groups tracks from the current library by artist, album, or genre. |

</details>

## Development and tests

For measurements, transition timing, and design references, see the [original implementation notes in Chinese](https://github.com/Caeruvis/iPod_Simulator/blob/32ab3e779fcb0411e8c471dcb7eb7c8b87dca331/README.md).

Both branches use [Swift](https://docs.swift.org/latest/documentation/the-swift-programming-language/) and SwiftUI. The default branch uses Swift 5 language mode. On the development branch, `MusicPlayerFunction.swift` shares playback state, `PlaybackQueue.swift` tracks the queue and history, and `PersonalMusic.swift` handles MusicKit. See [Swift concurrency](https://docs.swift.org/latest/documentation/the-swift-programming-language/concurrency/) for task cancellation and actor isolation.

On an Apple silicon Mac with Xcode, Python 3, FFmpeg, and ffprobe, boot an iOS simulator. From the repository root, replace the placeholder with its UDID.

```sh
xcrun simctl list devices booted
SIMULATOR_UDID="YOUR_SIMULATOR_UDID"
python3 tools/run-review-regressions.py --device "$SIMULATOR_UDID"
python3 tools/format-swift.py --check
```

On the **development branch**, you can also run Mac Catalyst checks and UI tests with an empty library or generated media.

```sh
python3 tools/run-review-regressions.py --mac-catalyst
python3 tools/run-ui-regressions.py --device "$SIMULATOR_UDID"
python3 tools/run-ui-regressions.py --device "$SIMULATOR_UDID" --media
```

<details>
<summary><strong>Focused tests and device checks</strong></summary>

The **Interaction Tests** scheme runs in a temporary project with its own app identifiers. The script uninstalls the test app and runner afterward. Reports go to `work/ui/` by default. Use `--work` to change the directory.

Append `--only` and a test name to a UI command. Use `--media` for tests that need songs, artwork, photos, or video.

| Area | Empty library | With `--media` |
| --- | --- | --- |
| Classic | `testRootShufflePage` | `testClassicNavigation`, `testClassicLyricsAndLongTitle`, `testMergedMusicLibrary` |
| Shuffle | — | `testShuffleHoldAndRelease`, `testShuffleVoiceOverIdle`, `testShuffleScanBoundary`, `testAutoAdvanceAndOutput` |
| nano | `testNanoHomeLayoutsAndMotion`, `testNanoRotationAndIconEditing`, `testNanoTopControls`, `testNanoFinishes` | `testNanoAutomaticAdvance`, `testNanoIndexAndStatusBar`, `testNanoPlaybackPanels` |

The suite uses test data for MusicKit, Photos, and output volume. Check real Apple Music authorization and playback, speaker volume, spoken announcements, haptics, steps, and microphone recordings on an authorized device.

</details>

## License

[MIT License](LICENSE)

<!-- Edit README_en_US.md first. Run cp README_en_US.md README.md to refresh the GitHub landing page. -->
