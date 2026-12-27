# iPod Simulator

在 **iPhone、iPad 和 Apple Silicon Mac** 上操作 **iPod Classic、iPod Shuffle 4 和 iPod Nano（第六代）**。三种机型共用一条音乐队列，切换机型可以继续听同一首歌。应用默认使用本地媒体。

## 运行与导入

1. 用 **Xcode 26.3** 或兼容的工具链打开 [iPod Simulator.xcodeproj](iPod%20Simulator.xcodeproj)，选择 `iPod Simulator` 方案。工程使用 **Swift 6** 语言模式，资源清理用到 **Swift 6.2** 的 [isolated deinit](https://github.com/swiftlang/swift-evolution/blob/main/proposals/0371-isolated-synchronous-deinit.md)。部署目标为 **iOS 18、iPadOS 18、macOS 15** 或更高版本。
2. 选模拟器、签名后的实体设备或 `My Mac (Mac Catalyst)`，运行应用。点击右上角的蓝色齿轮，在右侧的「选择设备风格」抽屉中切换机型。点抽屉外侧可关闭。
3. 切到 **Classic**，用转盘选择机内 **设置 → 曲库与媒体 → 从文件导入**。选择音乐、有声读物、Podcast、照片或视频。可多选。应用复制文件到自己的 `Documents/Media/`，遇到同名文件会加序号。导入音频会重新加载本地曲库并停止原播放。首次安装没有示例歌曲，设备提示音不计入曲库。
4. 在同一窗口点击 **新建本地播放列表**，输入名称，依次点选曲目。行尾的序号就是播放顺序。评分、列表、播客及有声读物的进度保存在本机。相同标题用文件标识或 MusicKit 曲目标识区分。

导入常用格式包括 MP3、M4A、M4B、WAV、FLAC、JPEG、PNG、HEIC、MP4 和 MOV。能否解码取决于文件内容与系统支持。读取失败时可在机内「设置 → 曲库与媒体」中重试。若正在播放 A 而 B 无法解码，播放状态仍属于 A，界面会提示 B 的错误。

## 照片与视频

首次进入 **Classic → 照片 / 视频** 或 **Nano → 照片** 时，应用才会请求[系统照片访问权限](https://developer.apple.com/documentation/photokit/delivering-an-enhanced-privacy-experience-in-your-photos-app)。可选择全部、部分或拒绝。应用只读取获准显示的非隐藏项目，不向系统相册写入内容。

- 图片出现在 Classic 和 Nano 的照片网格中，视频进入 Classic 的视频网格。手动导入的文件排在前面，系统相册按拍摄时间从新到旧排列。Apple Music 和本地曲库共用这两类媒体。
- 在 **Classic → 设置 → 曲库与媒体 → 照片与视频** 查看权限、刷新或调整已选项目。拒绝后仍然可以导入本地文件。相册删除或权限撤销会移除对应项目，正在看的项目被移除时返回网格。iCloud 中尚未下载的素材在浏览或播放时可能需要联网。

## 操作

| 机型 | 基本操作 | 返回和切换 |
| --- | --- | --- |
| [Classic 手册](https://cdsassets.apple.com/live/6GJYWVAV/user/locale/zh-cn/ma1195_ipod_classic_160gb_user_guide.pdf) | 沿转盘旋转，中心键选择。左右切歌，下方播放或暂停。 | MENU 逐级返回，保留父菜单的选中行、专辑和照片位置。 |
| [Shuffle 4 手册](https://cdsassets.apple.com/live/6GJYWVAV/user/locale/zh-cn/ma1550_ipod_shuffle_2015_user_guide.pdf) | 顶部选择随机、重复或 OFF。圆环控制切歌和音量，中央键播放或暂停。 | 中央键长按约 **2 秒** 锁定或解锁。拖出按键、切 OFF 或离开机型会取消手势。 |
| [nano 6 手册](https://cdsassets.apple.com/live/6GJYWVAV/user/locale/zh-cn/ma1551_ipod_nano_6thgen_user_guide.pdf) | 左右滑动主屏幕，轻按打开，长按整理图标。顶部加减键调音量。 | 右滑退回上一屏。长按标题栏或轻按机身右上长键，回到原来的图标页。 |

### Classic

- **音乐 → 歌曲** 按当前地区的自然顺序排列歌名，数字按数值比较。同名时先看艺人，再保留原顺序。选歌和后续播放使用屏幕上的顺序。专辑按碟号及曲号、播放列表按所选顺序播放。
- 从根菜单进入 **随机播放歌曲**，左栏上方是「开启」，下方是「关闭」，右栏保留封面预览。蓝色高亮跟随转轮，勾号标记当前设置。按中心键确认，按 MENU 返回原来的菜单行。只移动高亮不会改变设置，确认后保留当前歌曲、进度和播放或暂停状态。
- **正在播放** 沿用 [main 的原版布局](https://github.com/Caeruvis/iPod_Simulator/tree/e2a7e7df18bf95f10ff88e1f2da2c94b0d6de3f6/iPod%20Simulator/iPod%20Classic/Screen/Menu)。银色标题栏右边显示可执行的播放或暂停操作。左侧的 **100 × 100 点** 封面倾斜 **15°**，下方保留渐隐倒影。右侧保留新版的曲名、艺人、专辑、星级和队列位置。超出宽度的歌名先停留 **3 秒** 再滚动。
- **缺少封面** 时，歌曲列表、Cover Flow 和播放页显示冷灰色渐变底上的浅色双音符。图案参考 [The Gadgeteer 实拍](https://the-gadgeteer.com/2007/09/19/apple_ipod_classic/) 和 [Mobile-review 的 Cover Flow 照片](https://www.mobile-review.com/mp3/review/image/apple/ipod-classic-photo/scr/IMG_3347.jpg)，也可参阅 [O’Reilly 的说明](https://www.oreilly.com/library/view/ipod-the-missing/9780596155834/ch02s04.html)。颜色依据照片近似绘制，播放页沿用相同图案。网络封面载入后，封面和倒影一起更新。
- **音量** 和播放进度共用 **150 × 10 点** 的蓝银渐变条。平时转轮调音量，每格 **5%**，两端的时间换成扬声器图标。停转 **2 秒** 后恢复时间。中心键操作可对照 [Apple 使用手册第 24–26 页](https://cdsassets.apple.com/live/6GJYWVAV/user/ma1195_ipod_classic_160gb_user_guide.pdf#page=24)。
- 短按中心键依次切换 **进度 → 随机播放 → 评分 → 歌词（有内嵌歌词时）→ 歌曲信息**。进度每格 **5 秒**，暂停时定位仍暂停。随机可选关闭、歌曲或专辑。评分为本地 **0 至 5 星**。歌词来自本地文件，转轮逐行浏览。没有 Genius 数据时跳过该选项。长按中心键 **0.5 秒** 可直接评分，机内打开「评分与详情」后循环中还会显示详情。
- **Cover Flow** 里转动选择专辑，中心键打开曲目，再转动选择并确认。播放列表、艺人、专辑、类型、作曲者、有声读物、Podcast 都按所选分组建立队列。
- **设置** 中的随机、重复和本地音量限制影响实际播放。背光改变模拟屏亮度，均衡器仅显示预设值。语言切换作用于 Classic 菜单。机身颜色、深色模式、触感、提示音和 Shuffle 语音播报在同一菜单中。

[CNET 的实机录像](https://www.youtube.com/watch?v=K1bIbxgcF-4&t=109s) 展示了从艺人列表返回音乐菜单、再进入 Cover Flow 的过程。这里保留项目原版机身，按录像中左右栏的移动方式实现转场。退出 Cover Flow 时，两栏从外侧向中间合拢，参见 [Ars Technica 的实机评测](https://arstechnica.com/gadgets/2007/09/the-ipod-gets-a-makeover-a-review-of-the-ipod-nano-and-ipod-classic/)。时长为近似值。开启系统「减弱动态效果」时会直接切换页面。

### Shuffle 4

- 长按中央键约 **2 秒** 锁定或解锁，分别播放原有提示音，中央键始终显示播放／暂停图标，旁白不播报锁定状态。锁定后，正面五键和语音键的普通操作失效，顶部开关仍可切换随机、重复或 OFF。正在播放的音乐继续播放，已暂停的音乐保持暂停。在列表选择中，短按中央键确认，长按会取消选择并锁定。
- 切到随机或重复时，只播放对应的原始提示音。关闭提示音后换档保持安静，开启语音播报也不会读出模式名。切到 OFF 会停止当前提示并淡出音乐。
- 单击语音键读出曲名和艺人，遇到混排文字会分段切换[系统语音](https://developer.apple.com/documentation/avfaudio/avspeechsynthesisvoice)。纯汉字人名和很短的外语片段有时会识别错误，实际发音取决于已安装语音。双击读电量。可分别关闭播报和提示音。
- 按住 VoiceOver 键 **0.5 秒** 进入列表选择，听到提示音后播报当前列表。按语音键或下一首向后浏览，上一首反向浏览，短按中央键确认。
- 列表名全部读完时，音乐恢复到最新音量。此后 **2 秒** 无操作才退出选择，原播放队列和播放或暂停状态保持不变。切换列表后等新名称完整读完，混合语言以最后一段为准。按住按键期间不计时，读完后操作按键会从松手时重新计时。关闭旁白时直接从松手开始计时。
- 左右键按住 **0.45 秒** 开始快退或快进，每次移动的时长从 **2 秒** 逐渐增加到 **10 秒**。快进越过曲尾后，下一首从 **00:00** 开始，保留原来的播放或暂停状态。快退到本曲开头、快进换曲或按住期间自动换曲，都会结束这次连续操作。松开再按从初速开始。短按上一首时，已播放超过 **10 秒** 会回到本曲开头。
- 加减键每格 **5%**，Shuffle 机身不显示音量条。按住时每调一格播放一次原有提示音，播放和暂停时都生效。到达上限或下限后不再响，松开不补一格。关闭提示音仍可调节音量。
- 低电量提醒跟随当前档位。音量提示音与旁白可以同时播放。旁白期间本地歌曲会降低音量，结束后恢复到用户最新设置的音量。使用 Apple Music 时，旁白交给[系统单独混音](https://developer.apple.com/documentation/avfaudio/avspeechsynthesizer/usesapplicationaudiosession)，播放与暂停跟随 [MusicKit 的状态](https://developer.apple.com/documentation/musickit/musicplayer/playbackstatus)。朗读结束时保留手动暂停、切歌和 OFF 操作。

### iPod Nano（第六代）

机身沿用 Shuffle 的银色、侧边渐变和按键高光。轮廓取自 [Apple 第六代 iPod nano 使用手册第 5 页](https://cdsassets.apple.com/live/6GJYWVAV/user/locale/zh-cn/ma1551_ipod_nano_6thgen_user_guide.pdf#page=5) 的正视图。以机身宽度为基准，高度约为 **91.86%**，玻璃宽度约为 **89.42%**，方形触屏边长约为 **71.18%**。屏幕按 [Apple 技术规格](https://support.apple.com/zh-cn/112432) 保持 1∶1。各部件尺寸与触摸区域见 [NanoGeometry.swift](iPod%20Simulator/iPod%20Nano%206/NanoGeometry.swift)。

**主屏幕** 默认采用 [CNET 拍摄的 1.2 版大图标](https://www.youtube.com/watch?v=3KsOewmo3yA&t=8s)。首次打开时，“音乐”居中，两侧露出“正在播放”和“收音机”。在 **设置 → 通用 → 主屏幕 → 小图标** 切换到四格布局。长按图标进入整理模式，拖到新位置或屏幕边缘换页，长按图标或按右上长键保存。排列和图标大小会保留。参见 [Apple 手册第 15 页](https://cdsassets.apple.com/live/6GJYWVAV/user/locale/zh-cn/ma1551_ipod_nano_6thgen_user_guide.pdf#page=15)。

**手势与动画** 参考 [CNET 演示的列表、返回及旋转操作](https://www.youtube.com/watch?v=AWqzw7yVi8c&t=45s)。滑动主屏时壁纸留在原位。进入应用时整页从右侧滑进，右滑时标题栏和内容一起移开，下面的列表保留滚动位置。短拖松手会回到原页，到达首尾时会回弹。双指扭转会以 **90°** 为单位旋转屏幕。转场时长是按视频估算的，系统启用“减弱动态效果”后会直接切换。机身右上长键沿用模拟器的回主屏功能。

| 四格默认顺序 | 应用 | 操作 |
| --- | --- | --- |
| 第一页 | 正在播放、音乐 | 在歌曲列表右侧拖动索引，点标题回到顶部，左滑查看长名称。点封面隐藏或显示控制，左滑依次查看进度和内嵌歌词。点右下角查看评分和专辑曲目。 |
| 第一页 | 收音机、健身 | 拖动刻度调频，点频率放大显示，左滑可暂停和回放。**模拟 FM** 使用本地循环底噪模拟 15 分钟的时间轴。健身可查看步行记录。 |
| 第二页 | 时钟、照片 | 轻按表盘后用左右箭头切换，点中间的序号查看世界时钟。左滑进入秒表、分圈和倒计时。照片支持左右切换、双击放大、拖动和幻灯片。 |
| 第二页 | Podcast、语音备忘录 | 按节目和单集选择本地播客并续播。授权后可录音、停止、回放和确认删除。录音存放在 `Documents/Voice Memos/`。 |
| 第三页 | 设置、Genius 混曲 | 调整通用选项、播放方式和机身颜色。左右滑动专辑拼图，点中央播放，点右下角选择分类。**模拟 Genius** 按当前曲库的艺人、专辑或类型生成队列。 |

播放页按 [CNET 的实机画面](https://www.youtube.com/watch?v=3KsOewmo3yA&t=104s) 和 [Apple 手册第 19–20 页](https://cdsassets.apple.com/live/6GJYWVAV/user/locale/zh-cn/ma1551_ipod_nano_6thgen_user_guide.pdf#page=20) 排列封面、表演者、歌名和专辑。播放时短暂停留在首屏会淡出控件，暂停后保持显示。长按前进或后退键可快进、快退，拖进度条时向上移能精细定位。混曲、模拟收音机与时钟分别参考 [第 26 页](https://cdsassets.apple.com/live/6GJYWVAV/user/locale/zh-cn/ma1551_ipod_nano_6thgen_user_guide.pdf#page=26)、[第 28–30 页](https://cdsassets.apple.com/live/6GJYWVAV/user/locale/zh-cn/ma1551_ipod_nano_6thgen_user_guide.pdf#page=28) 和 [第 42–43 页](https://cdsassets.apple.com/live/6GJYWVAV/user/locale/zh-cn/ma1551_ipod_nano_6thgen_user_guide.pdf#page=42)。表盘切换条和淡出参考 [iDownloadBlog 的实机演示](https://www.youtube.com/watch?v=ZVgH7xIBHgg&t=227s)，本版提供五款表盘。

**健身** 使用 [Core Motion 计步器](https://developer.apple.com/documentation/coremotion/cmpedometer)，首次查询需用户点按。无传感器或未获授权时显示具体状态。开始步行前可调整体重，默认 **60 kg**。热量按中速平地步行的 **3.8 MET**、体重和运动小时数估算，依据[活动能耗汇编第 17190 项](https://pacompendium.com/walking/)及 [MET 能耗换算](https://pmc.ncbi.nlm.nih.gov/articles/PMC9453687/)。

## Apple Music

范围是**已授权的个人曲库**。应用通过 [MusicAuthorization](https://developer.apple.com/documentation/musickit/musicauthorization) 请求许可，以 [MusicLibraryRequest](https://developer.apple.com/documentation/musickit/musiclibraryrequest) 分页读取歌曲、艺人、专辑、封面和列表，用 [ApplicationMusicPlayer](https://developer.apple.com/documentation/musickit/applicationmusicplayer) 播放。没有全目录搜索。

1. 为运行目标选择正确的团队和签名。按 [Apple 的配置说明](https://developer.apple.com/help/account/services/musickit) 在实际 App ID 的 App Services 中启用 **MusicKit**。本地临时签名仅用于离线验证。
2. 在 **Classic → 设置 → 曲库与媒体** 中选择“授权并读取 Apple Music”。拒绝时保留本地访问，已授权但为空和读取失败会分别显示。可随时切回本地曲库。
3. Classic 转轮、Shuffle 加减键和 Nano 顶部音量键控制 **Apple Music 所用的系统输出**，会影响同一输出上的其他声音。本地曲库仍用独立音量和音量上限。Mac Catalyst 通过 Core Audio 读取并调节默认输出的主音量或左右声道。没有可写音量的输出不会显示虚假的变化。
4. iPhone 和 iPad 的 [outputVolume](https://developer.apple.com/documentation/avfaudio/avaudiosession/outputvolume) 为只读。实体设备通过 [MPVolumeView](https://developer.apple.com/documentation/mediaplayer/mpvolumeview) 中可用的滑块响应音量操作。Classic 和 Nano 显示音量条，Shuffle 将控件放在机身后方。系统未提供可用滑块或输出设备固定音量时，请使用系统或外接设备的音量控制。普通模拟器不模拟可写的系统输出。
5. 播放器监听队列与播放状态变更，按 [currentEntry](https://developer.apple.com/documentation/musickit/musicplayer/queue/currententry) 更新曲目、封面、队列位置及计时，另有定时同步。交接时若新曲暂时无法确认，保留原来的计时，等新曲信息可用后再一起更新。

**专辑合并** 使用 [MusicLibrarySectionedRequest](https://developer.apple.com/documentation/musickit/musiclibrarysectionedrequest) 按曲库专辑标识分组。Cover Flow 和「音乐 → 专辑」共用分组。封面网址不同、缺图、客串艺人和多碟曲目都可以归入同一张专辑。翻面时按碟号和曲号排序，原曲库及播放列表顺序不变。曲库未提供专辑标识时按专辑名和专辑艺人匹配，缺少专辑艺人时采用演唱者。同名、同艺人的多个版本需要专辑标识才能准确区分。本地文件按专辑和专辑艺人归组。若同名专辑只有一位演唱者，个别曲目缺少封面也可合并。

## 开发与测试

- `Models/MusicPlayerFunction.swift` 负责共享播放状态，`PlaybackQueue.swift` 维护队列和历史。`MediaLibrary.swift` 读取本地文件，`PersonalMusic.swift` 隔离 MusicKit。元数据读取使用 [AVFoundation 异步加载](https://developer.apple.com/documentation/avfoundation/loading-media-data-asynchronously)，状态更新遵循 [Swift 并发与主执行器隔离](https://docs.swift.org/latest/documentation/the-swift-programming-language/concurrency/)。
- `ClassicNavigation.swift` 根据当前页面解释转盘输入。`ClassicSlide.swift` 计算左右栏、整页和专辑翻面的进度，由 [TimelineView](https://developer.apple.com/documentation/swiftui/timelineview) 刷新。`ShuffleController.swift` 处理按下、松开、取消和列表超时。`NanoState.swift` 保留主屏页码、路径与计时状态。
- Nano 的手势通过 [DragGesture.Value](https://developer.apple.com/documentation/swiftui/draggesture/value) 中的位移和预计落点决定翻页。计时、长按快进和控件淡出根据[任务取消规则](https://docs.swift.org/swift-book/documentation/the-swift-programming-language/concurrency/)停止更新。
- `testNanoHomeLayoutsAndMotion` 检查两种主屏、滑动和短拖回弹，`testNanoRotationAndIconEditing` 检查双指旋转与整理图标。加上 `--media` 后，`testNanoAutomaticAdvance` 验证模拟队列自动换曲，`testNanoIndexAndStatusBar` 检查索引和长名称，`testNanoPlaybackPanels` 检查进度、歌词、评分与返回。
- `testNanoTopControls` 检查顶部按键的触摸范围、音量变化和跨级返回，`testNanoFinishes` 检查深色模式下的机身配色。
- `tests/ShuffleRegression.swift` 检查多语旁白、音频中断、手动暂停、自动换曲、逐格提示音及长按边界。`testShuffleHoldAndRelease` 和 `testAutoAdvanceAndOutput` 检查本地和模拟 Apple Music 调音时没有音量条。`testShuffleScanBoundary` 长按跨曲后切到 Classic 检查歌名和时间。真实 Apple Music 账号和系统输出音量需在授权的实体设备上验证。
- 自动测试要求 Xcode、Python 3、FFmpeg 和 ffprobe。模拟器回归、界面测试使用已启动的模拟器。下列命令在仓库根目录执行，将 `SIMULATOR_UDID` 设为实际设备标识。

```sh
xcrun simctl list devices booted
python3 tools/run-review-regressions.py --device "$SIMULATOR_UDID"
python3 tools/run-review-regressions.py --mac-catalyst
python3 tools/run-ui-regressions.py --device "$SIMULATOR_UDID"
python3 tools/run-ui-regressions.py --device "$SIMULATOR_UDID" --media
python3 tools/format-swift.py --check
```

**界面测试** 由 `Interaction Tests` 方案执行。脚本使用独立应用标识和临时工程，结束后卸载该次测试应用及测试运行器。默认在 `work/ui/` 留下 Xcode 测试报告，可通过 `--work` 指定其他目录。`--media` 生成低音量测试信号、内嵌封面、同名曲目、损坏音频、播客、照片和短视频。`--only testClassicNavigation` 可单独复测选歌路径，`--only testRootShufflePage` 可复测随机播放子页的进入、选择、确认和返回。`--media --only testMergedMusicLibrary` 在临时工程中用合成的 MusicKit 元数据模拟授权，验证三首歌合为一张封面、翻面选歌、跨碟切歌及返回。测试服务只放进临时工程。可用 `--media --only testAutoAdvanceAndOutput` 复测标题排序、自动切歌和三款机型的音量操作，用 `--media --only testClassicLyricsAndLongTitle` 验证有无内嵌歌词的中心键顺序。标准测试使用可控的照片授权和系统音量替身，不读取个人相册或修改系统音量。

**人工验收** 仍需在实际授权的设备上检查 Apple Music 读取与播放、真实外放与语音、实体触感、运动计步以及[麦克风录音](https://developer.apple.com/documentation/avfaudio/avaudiorecorder)。自动测试对账号授权和传感器数据使用可控的测试输入。

## License

[MIT License](LICENSE)
