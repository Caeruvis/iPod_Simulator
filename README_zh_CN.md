<img align="right" width="76" alt="" src="iPod%20Simulator/Assets.xcassets/AppIcon.appiconset/iPod%20Simulator-iOS-Default-1024x1024@1x.png">

# iPod Simulator

[English](README_en_US.md) · **[简体中文](README_zh_CN.md)**

转动 **iPod classic** 的转盘，在 **Cover Flow** 里翻看专辑、选一首歌，再切到 **iPod shuffle**，按下语音键听歌名和艺人。**iPod Simulator** 是一款用 SwiftUI 编写的音乐播放器，支持 iPhone、iPad 和 Mac。各机型共用一个播放器，切换机型后可以接着听同一首歌。

## 选择分支

| 分支 | 机型 | 添加音乐的方式 |
| --- | --- | --- |
| [`main`](https://github.com/Caeruvis/iPod_Simulator/tree/main) · 默认分支 | iPod classic、iPod shuffle（第 4 代） | 构建前，在 Xcode 里把自己的歌曲加入应用资源。 |
| [`codex/ipod-classic-shuffle-nano`](https://github.com/Caeruvis/iPod_Simulator/tree/codex/ipod-classic-shuffle-nano) · 开发分支 | 以上两款及 iPod nano（第 6 代） | 在应用内导入文件，或连接 Apple Music 个人曲库。 |

## 播放第一首歌

用 **Xcode** 打开 [iPod Simulator.xcodeproj](iPod%20Simulator.xcodeproj)，选择 **iPod Simulator** 方案。运行目标可选 iOS 模拟器、已配置签名的 iPhone 或 iPad，也可选 **My Mac (Mac Catalyst)**。两个分支都支持 iOS 和 iPadOS **18** 及以上版本。应用自带设备提示音，歌曲需要自行添加。

### 默认分支

1. 把一首 **MP3** 或 **M4A** 拖入 Xcode 左侧的 `iPod Simulator` 分组，在 **Target Membership** 中勾选应用目标。[曲库加载代码](iPod%20Simulator/Models/MusicPlayerFunction.swift) 会扫描构建后应用资源目录的第一层。
2. 按 **⌘R** 运行。沿 Classic 的转盘滑动，选中「音乐」，按中心键进入音乐菜单。选择「歌曲」，再选中一首歌，按中心键播放。
3. 按 **MENU** 返回。进入「音乐 → Cover Flow」可按专辑选歌。随应用打包的照片和视频也可以从主菜单的「照片」和「视频」打开。

如果转盘一直显示「正在载入...」，请在 **Build Phases → Copy Bundle Resources** 中确认至少有一首歌，再重新构建。放在应用资源子目录里的歌曲会被跳过。

### 开发分支

要体验文件导入和 nano，可以直接克隆开发分支。

```sh
git clone --branch codex/ipod-classic-shuffle-nano https://github.com/Caeruvis/iPod_Simulator.git
```

1. 用 **Xcode 26.3** 或兼容版本打开工程，按 **⌘R** 运行。工程使用 Swift 6 语言模式和 [isolated deinit](https://github.com/swiftlang/swift-evolution/blob/main/proposals/0371-isolated-synchronous-deinit.md)。Mac Catalyst 版本需要 macOS **15** 或更高版本。
2. Classic 默认显示中文。要使用英文菜单，用转盘进入「设置」，选中「语言」并按中心键。机型选择、媒体管理窗口和 nano 仍使用中文。
3. 在 Classic 机内打开 **设置 → 曲库与媒体**，选择 **从文件导入 → 音乐**，选一首或多首歌，导入后点「完成」。
4. 按 **MENU** 回到主菜单，进入 **音乐 → 歌曲**，选好曲目后按中心键播放。

## 切换机型

点右上角的齿轮，在「选择设备风格」里选择机型。如果抽屉仍然打开，点外侧即可关闭。下表中的机型名称链接到 Apple 的原版使用手册。

| 机型 | 浏览与播放 | 其他操作 |
| --- | --- | --- |
| [iPod classic](https://cdsassets.apple.com/live/6GJYWVAV/user/locale/zh-cn/ma1195_ipod_classic_160gb_user_guide.pdf) | 沿转盘滑动，按中心键确认，按 **MENU** 返回。 | 左右键切歌，下方按键播放或暂停。 |
| [iPod shuffle · 第 4 代](https://cdsassets.apple.com/live/6GJYWVAV/user/locale/zh-cn/ma1550_ipod_shuffle_2015_user_guide.pdf) | 如果开关在 **OFF**，先切到随机或全部循环。中央键播放或暂停，**+** 和 **−** 调音量。 | 长按中央键 **2 秒** 锁定或解锁。语音键按一次听歌名和艺人，按两次听电量。 |
| [iPod nano · 第 6 代](https://support.apple.com/zh-cn/docs/ipod/133018) · 开发分支 | 左右滑动主屏幕，轻点图标打开应用。用顶部按键调音量。 | 右滑返回上一屏。长按标题栏或轻点机身右上方的长条键回到主屏幕。 |

## 开发分支使用指南

<details>
<summary><strong>本地文件、播放列表、照片和视频</strong></summary>

进入 **Classic → 设置 → 曲库与媒体**，点「从文件导入」，选择音乐、有声读物、Podcast、照片或视频。常见格式包括 MP3、M4A、M4B、WAV、FLAC、JPEG、PNG、HEIC、MP4 和 MOV。能否播放取决于文件内容和系统支持。

- **导入音频会停止播放并切换到本地曲库。** 应用将文件复制到 `Documents/Media/`，同名文件会自动加序号。导入照片和视频会保留当前音乐来源。读取失败时点「重新读取当前曲库」重试。
- 本地曲库有歌后，点「新建本地播放列表」。输入名称，按顺序选歌，再点「保存」。行尾的数字就是播放顺序。播放列表、评分、播客和有声读物的进度都保存在本机。
- 打开 Classic 或 nano 的「照片」、Classic 的「视频」，或在媒体窗口中选择「照片与视频 → 允许访问系统照片」，可以申请系统相册权限。可授权访问全部或部分项目，也可以只用手动导入的文件。
- 手动导入的内容排在前面，其后是获准访问且未隐藏的系统相册项目，按拍摄时间从新到旧排列。应用只读取系统相册。在「照片与视频」中可刷新或调整已选项目。仅存于 iCloud 的素材需要联网加载。

</details>

<details>
<summary><strong>Apple Music 授权与音量</strong></summary>

1. 在 Xcode 里选择签名团队，设置真机使用的应用标识，按 [Apple 的说明为对应 App ID 启用 MusicKit](https://developer.apple.com/help/account/services/musickit/)。
2. 打开 **Classic → 设置 → 曲库与媒体**，点「授权并读取 Apple Music」。已授权时选择「使用 Apple Music 个人曲库」。点「切换到本地曲库」可切回本地文件。
3. 这里可以浏览个人曲库。应用通过 [MusicLibraryRequest](https://developer.apple.com/documentation/musickit/musiclibraryrequest) 读取曲库，用 [ApplicationMusicPlayer](https://developer.apple.com/documentation/musickit/applicationmusicplayer) 播放，暂不支持搜索整个 Apple Music 目录。

应用会记住上次使用的曲库。若 Apple Music 授权仍有效，启动时会先显示缓存的歌曲、专辑和播放列表，再在后台检查更新。如果已经开始播放，更新会在下次启动或手动点「重新读取当前曲库」时显示。撤销授权后，应用会清除缓存并切回本地曲库。

**调节 Apple Music 音量会改变系统输出音量**，同一输出设备上的其他声音也会受影响。本地播放有独立音量和音量上限。iPhone 和 iPad 真机使用 [MPVolumeView](https://developer.apple.com/documentation/mediaplayer/mpvolumeview)，Mac 使用 Core Audio。使用固定音量输出或 iOS 模拟器时，请在电脑或外接设备上调节音量。

Cover Flow 和「专辑」优先按 Apple Music 曲库中的专辑标识分组。缺少标识时，按专辑名和专辑艺人匹配，标签相同的多个版本可能合在一起。Apple Music 专辑按碟号和曲号排序，本地专辑保留扫描顺序，播放列表保留各自的顺序。

</details>

<details>
<summary><strong>Classic · 正在播放、随机播放和评分</strong></summary>

- **音乐 → 歌曲** 按当前地区的习惯排列歌名，数字按数值排序。同名时先看艺人，再保留原顺序。选歌后按屏幕上的顺序播放。在 **Cover Flow** 里按中心键打开专辑，再选歌。
- **随机播放歌曲** 中的勾号标记当前设置。转动转盘选中「开启」或「关闭」，按中心键确认。当前歌曲、播放进度和播放或暂停状态保持不变。
- 在「正在播放」界面转动转盘调音量，每格 **5%**，停转 **2 秒** 后恢复时间显示。过长的歌名停留 **3 秒** 后开始滚动。缺少封面时显示双音符图案。
- 短按中心键依次切换 **进度 → 随机播放 → 评分 → 歌词 → 详情 → 歌曲信息**。调进度时每格 **5 秒**。带内嵌歌词的本地歌曲会显示歌词。在「设置 → 评分与详情」中开启详情页。长按中心键 **0.5 秒** 后松开，可直接转动转盘评 **0 至 5 星**。
- 「设置」还可调整重复模式、本地音量上限、模拟背光、机身颜色、深色模式、触感、提示音和 Shuffle 语音播报。均衡器仅显示预设名称。系统开启「减弱动态效果」后会跳过页面转场。

</details>

<details>
<summary><strong>Shuffle · 语音播报、选择列表和长按操作</strong></summary>

- 按住 **VoiceOver** 键 **0.5 秒**，听到当前播放列表的名称后，按语音键或下一首向后浏览，按上一首向前浏览，短按中央键确认。
- 列表名读完且所有按键松开后，**2 秒** 无操作会退出选择，原队列保持不变。关闭语音播报时从松手开始计时。混合语言的发音取决于设备安装的系统语音。
- 按住左右键 **0.45 秒** 开始快退或快进，每次移动的时长从 **2 秒** 逐渐增加到 **10 秒**。退到曲首或发生切歌后停止连续操作。播放超过 **10 秒** 时，短按上一首回到本曲开头。
- 长按 **+** 或 **−** 连续调节音量，每格 **5%**。开启提示音后，每调一格响一次。Shuffle 机身没有音量条。语音播报期间本地音乐会暂时降低音量，播报结束后恢复到最新设置的音量。
- 锁定后保持原播放状态，顶部开关仍可用。切到 **OFF** 会停止播报并暂停播放，本地音乐会淡出。手指移出按键或切换机型会取消当前手势。

</details>

<details>
<summary><strong>nano · 主屏幕、播放控制和应用</strong></summary>

左右滑动可切换大图标。在 **设置 → 通用 → 主屏幕 → 小图标** 切到每页四个图标的布局。长按图标进入整理模式，拖到屏幕边缘换页，再次长按或按右上方的长条键保存。双指扭转可让屏幕每次旋转 **90°**。

| 应用 | 操作 |
| --- | --- |
| 音乐、正在播放 | 拖动右侧索引定位，点标题回到顶部，左滑查看长名称。点封面显示控制，左滑查看进度和内嵌歌词。拖动进度条时向上移可精细定位。点一次上一首回到本曲开头，快速点两次切到上一首。 |
| 收音机、健身 | 拖动刻度调频，左滑可暂停或回放。**模拟 FM** 用本地底噪模拟 **15 分钟** 的时间轴。健身在支持计步的设备上经授权后使用 [Core Motion](https://developer.apple.com/documentation/coremotion/cmpedometer)。 |
| 时钟、照片 | 点表盘，再用左右箭头切换样式，或点中间的序号打开世界时钟。左滑进入秒表和倒计时。照片支持左右切换、双击放大和幻灯片播放。 |
| Podcast、语音备忘录 | 继续收听本地播客。授予麦克风权限后可以录音、回放和删除，录音存放在 `Documents/Voice Memos/`。 |
| 设置、Genius 混曲 | 调整播放方式和机身颜色。左右滑动切换混曲，点中央播放。**模拟 Genius** 按当前曲库中的艺人、专辑或类型生成队列。 |

</details>

## 开发与测试

机身尺寸、转场时长和设计参考见[早期实现记录](https://github.com/Caeruvis/iPod_Simulator/blob/32ab3e779fcb0411e8c471dcb7eb7c8b87dca331/README.md)。

两个分支都用 [Swift](https://docs.swift.org/latest/documentation/the-swift-programming-language/) 和 SwiftUI 编写。默认分支采用 Swift 5 语言模式。开发分支中，`MusicPlayerFunction.swift` 管理共享播放状态，`PlaybackQueue.swift` 维护队列和历史，`PersonalMusic.swift` 负责 MusicKit。任务取消和并发隔离机制见 [Swift 并发文档](https://docs.swift.org/latest/documentation/the-swift-programming-language/concurrency/)。

在装有 Xcode、Python 3、FFmpeg 和 ffprobe 的 Apple 芯片 Mac 上启动 iOS 模拟器。在仓库根目录执行以下命令，将占位内容替换为模拟器的实际 UDID。

```sh
xcrun simctl list devices booted
SIMULATOR_UDID="YOUR_SIMULATOR_UDID"
python3 tools/run-review-regressions.py --device "$SIMULATOR_UDID"
python3 tools/format-swift.py --check
```

在 **开发分支** 还可运行 Mac Catalyst 回归测试，并分别使用空曲库和生成的测试媒体运行界面测试。

```sh
python3 tools/run-review-regressions.py --mac-catalyst
python3 tools/run-ui-regressions.py --device "$SIMULATOR_UDID"
python3 tools/run-ui-regressions.py --device "$SIMULATOR_UDID" --media
```

<details>
<summary><strong>单项测试与真机验收</strong></summary>

**Interaction Tests** 方案在临时工程里使用独立应用标识。脚本结束后会卸载测试应用和测试运行器。报告默认保存在 `work/ui/`，可用 `--work` 更改目录。

在界面测试命令末尾加上 `--only` 和测试名称即可单独运行。需要歌曲、封面、照片或视频时加上 `--media`。

| 机型 | 空曲库 | 使用 `--media` |
| --- | --- | --- |
| Classic | `testRootShufflePage` | `testClassicNavigation`、`testClassicLyricsAndLongTitle`、`testMergedMusicLibrary` |
| Shuffle | — | `testShuffleHoldAndRelease`、`testShuffleVoiceOverIdle`、`testShuffleScanBoundary`、`testAutoAdvanceAndOutput` |
| nano | `testNanoHomeLayoutsAndMotion`、`testNanoRotationAndIconEditing`、`testNanoTopControls`、`testNanoFinishes` | `testNanoAutomaticAdvance`、`testNanoIndexAndStatusBar`、`testNanoPlaybackPanels` |

自动测试使用模拟的 MusicKit 曲库、照片权限和输出音量。Apple Music 实际授权与播放、外放音量、语音播报、触感、计步和麦克风录音需要在已授权的真机上检查。

</details>

## 许可证

[MIT 许可证](LICENSE)
