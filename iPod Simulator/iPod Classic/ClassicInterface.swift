
//
//  iPodClassic.swift
//  iPod Simulator
//
//  Created by 杨哲仁 on 2025/6/17.
//

import SwiftUI

// MARK: - Index 光标位置
class Index: ObservableObject {
    @Published var selectedIndex: Int = 0
}

// MARK: - 菜单状态枚举
enum MenuState: Hashable {
    case root, music, songs, nowPlaying
    case video, picture, random, coverflow
}

enum ClassicNavigationDirection {
    case forward
    case backward
}

enum ClassicMotion {
    // Apple 未公开精确时长；这些参数用于后续按实机录像校准。
    static let menuTransition = Animation.easeInOut(duration: 0.24)
    static let coverBrowse = Animation.easeInOut(duration: 0.26)
    static let coverOpen = Animation.easeInOut(duration: 0.48)
    static let videoControls = Animation.easeOut(duration: 0.2)
}

// MARK: - 菜单数据与状态
class MenuCase: ObservableObject {
    @Published var menuState: MenuState = .root
    @Published var rootItems = ["音乐", "视频", "照片", "随机播放歌曲", "正在播放"]
    @Published var musicItems = ["Cover Flow", "歌曲"]
    @Published var songsItems = []
    @Published var randomItems = ["开启","关闭"]
    @Published var videoItems: [URL] = []
    @Published var pictureItems: [URL] = []
    @Published var selectedIndex: Int = 0
    @Published var isCoverFlowAlbumOpen: Bool = false
    @Published var coverFlowSongIndex: Int = 0
    @Published var currentVideo: URL? = nil
    @Published var isPlaying: Bool = false
    @Published var isPictureOpen: Bool = false
    @Published var navigationDirection: ClassicNavigationDirection = .forward
    @Published var isMergingFromCoverFlow: Bool = false
    @Published var fastScrollLetter: String? = nil
    private var navigationStack: [MenuState] = []

    func navigate(to state: MenuState) {
        guard state != menuState else { return }
        navigationStack.append(menuState)
        navigationDirection = .forward
        isMergingFromCoverFlow = false
        withAnimation(ClassicMotion.menuTransition) {
            menuState = state
        }
    }

    func navigateBack(to state: MenuState, mergeFromCoverFlow: Bool = false) {
        let destination = navigationStack.popLast() ?? state
        navigationDirection = .backward
        isMergingFromCoverFlow = mergeFromCoverFlow
        withAnimation(ClassicMotion.menuTransition) {
            menuState = destination
        }

        if mergeFromCoverFlow {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in
                self?.isMergingFromCoverFlow = false
            }
        }
    }
}

// MARK: - 菜单控制器
class MenuController: ObservableObject {
    @Published var serial: Index
    @Published var menuCase: MenuCase
    
    var onTapAction: ((Int) -> Void)?
    
    init(serial: Index, menuCase: MenuCase) {
        self.serial = serial
        self.menuCase = menuCase
    }
    
    func handleTap() {
        onTapAction?(serial.selectedIndex)
    }
}

class MenuButton: ObservableObject {
    @Published var serial: Index
    @Published var menuCase: MenuCase
    
    var onTapAction: ((Int) -> Void)?
    
    init(serial: Index, menuCase: MenuCase) {
        self.serial = serial
        self.menuCase = menuCase
    }
    
    func handleTap() {
        onTapAction?(serial.selectedIndex)
        
        switch menuCase.menuState {
        case .root:
            // 在根菜单，按 MENU 没反应
            break
        case .music, .video, .nowPlaying, .random:
            if menuCase.menuState == .video, menuCase.isPlaying {
                menuCase.isPlaying = false
                menuCase.currentVideo = nil
            } else {
                menuCase.navigateBack(to: .root)
            }
        case .picture:
            if menuCase.isPictureOpen {
                menuCase.isPictureOpen = false
            } else {
                menuCase.navigateBack(to: .root)
            }
        case .coverflow:
            if menuCase.isCoverFlowAlbumOpen {
                withAnimation(ClassicMotion.coverOpen) {
                    menuCase.isCoverFlowAlbumOpen = false
                    menuCase.coverFlowSongIndex = 0
                }
            } else {
                menuCase.navigateBack(to: .music, mergeFromCoverFlow: true)
            }
        case .songs:
            menuCase.navigateBack(to: .music)
        }
    }
}

// MARK: - iPod 主体
struct iPodClassic: View {
    @EnvironmentObject var vm: MusicPlayerViewModel
    @StateObject var serial: Index
    @StateObject var menuCase: MenuCase
    @StateObject var menuController: MenuController
    @StateObject var menuButton: MenuButton
    @State private var lastWheelStepDate = Date.distantPast
    @State private var consecutiveFastSteps = 0
    @State private var fastScrollHideTask: Task<Void, Never>?
    
    init() {
        let serial = Index()
        let menuCase = MenuCase()
        _serial = StateObject(wrappedValue: serial)
        _menuCase = StateObject(wrappedValue: menuCase)
        _menuController = StateObject(wrappedValue: MenuController(serial: serial, menuCase: menuCase))
        _menuButton = StateObject(wrappedValue: MenuButton(serial: serial, menuCase: menuCase))
    }
    
    var body: some View {
        ZStack(alignment: .top) {
            RoundedRectangle(cornerSize: CGSize(width: 30, height: 30))
                .frame(width: 339.9, height: 569.25)
                .foregroundStyle(.silver)
                .overlay(
                    RoundedRectangle(cornerRadius: 30)
                        .fill(
                            LinearGradient(
                                gradient: Gradient(colors: [
                                    Color.white.opacity(0.4),
                                    Color.clear
                                ]),
                                startPoint: .top,
                                endPoint: .center
                            )
                        )
                        .blendMode(.screen)
                )
                .shadow(color: .grey, radius: 10)
            
            VStack(spacing: 20) {
                Screen()
                    .frame(height: 275)
                    .environmentObject(serial)
                    .environmentObject(vm)
                    .environmentObject(menuCase)
                    .environmentObject(menuController)
                    .environmentObject(menuButton)
                
                ClickWheel { delta in
                    switch menuCase.menuState {
                    case .root:
                        serial.selectedIndex = (serial.selectedIndex + delta).clamped(to: 0...menuCase.rootItems.count - 1)
                    case .music:
                        serial.selectedIndex = (serial.selectedIndex + delta).clamped(to: 0...menuCase.musicItems.count - 1)
                    case .coverflow:
                        guard !vm.albums.isEmpty else { break }

                        if menuCase.isCoverFlowAlbumOpen {
                            let album = vm.albums[menuCase.selectedIndex.clamped(to: 0...vm.albums.count - 1)]
                            guard !album.songIndices.isEmpty else { break }
                            menuCase.coverFlowSongIndex = (menuCase.coverFlowSongIndex + delta)
                                .clamped(to: 0...album.songIndices.count - 1)
                        } else {
                            menuCase.selectedIndex = (menuCase.selectedIndex + delta)
                                .clamped(to: 0...vm.albums.count - 1)
                            menuCase.coverFlowSongIndex = 0
                        }
                    case .video:
                        serial.selectedIndex = (serial.selectedIndex + delta).clamped(to: 0...menuCase.videoItems.count - 1)
                    case .picture:
                        serial.selectedIndex = (serial.selectedIndex + delta).clamped(to: 0...menuCase.pictureItems.count - 1)
                    case .songs:
                        handleSongRotation(delta)
                    case .random:
                        serial.selectedIndex = (serial.selectedIndex + delta).clamped(to: 0...menuCase.randomItems.count - 1)
                    default:
                        break
                    }
                }
                .environmentObject(menuController)
                .environmentObject(menuCase)
                .environmentObject(menuButton)
            }
        }
    }

    private func handleSongRotation(_ delta: Int) {
        guard !vm.songs.isEmpty else { return }

        let now = Date()
        if now.timeIntervalSince(lastWheelStepDate) < 0.13 {
            consecutiveFastSteps += 1
        } else {
            consecutiveFastSteps = 0
        }
        lastWheelStepDate = now

        if vm.songs.count > 100, consecutiveFastSteps >= 4 {
            jumpToAdjacentInitial(delta)
        } else {
            serial.selectedIndex = (serial.selectedIndex + delta)
                .clamped(to: 0...vm.songs.count - 1)
        }
    }

    private func jumpToAdjacentInitial(_ delta: Int) {
        var groups: [(letter: String, index: Int)] = []

        for (index, song) in vm.songs.enumerated() {
            let letter = leadingInitial(for: song.name)
            if groups.last?.letter != letter {
                groups.append((letter, index))
            }
        }

        guard !groups.isEmpty else { return }
        let currentGroup = groups.lastIndex { $0.index <= serial.selectedIndex } ?? 0
        let targetGroup = (currentGroup + delta).clamped(to: 0...groups.count - 1)
        serial.selectedIndex = groups[targetGroup].index
        menuCase.fastScrollLetter = groups[targetGroup].letter

        fastScrollHideTask?.cancel()
        fastScrollHideTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(1))
            guard !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: 0.12)) {
                menuCase.fastScrollLetter = nil
            }
        }
    }

    private func leadingInitial(for title: String) -> String {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let first = trimmed.first else { return "#" }
        return String(first).uppercased()
    }
}

// MARK: - 工具方法
extension Comparable {
    func clamped(to limits: ClosedRange<Self>) -> Self {
        return min(max(self, limits.lowerBound), limits.upperBound)
    }
}
 
#Preview {
    let vm = MusicPlayerViewModel()
    let menuCase = MenuCase()
    
    ContentView()
        .environmentObject(vm)
        .environmentObject(menuCase)
}
