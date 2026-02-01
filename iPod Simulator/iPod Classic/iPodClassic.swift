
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
    @Published var currentVideo: URL? = nil
    @Published var isPlaying: Bool = false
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
        case .music, .video, .nowPlaying, .picture, .random:
            menuCase.menuState = .root   // 一律跳回主菜单
        case .coverflow, .songs:
            menuCase.menuState = .music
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
    
    var images: [UIImage] {
        vm.songs.compactMap { $0.artwork }
    }
    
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
            
            VStack {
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
                        menuCase.selectedIndex = (menuCase.selectedIndex + delta).clamped(to: 0...images.count - 1)
                    case .video:
                        serial.selectedIndex = (serial.selectedIndex + delta).clamped(to: 0...menuCase.videoItems.count - 1)
                    case .picture:
                        serial.selectedIndex = (serial.selectedIndex + delta).clamped(to: 0...menuCase.pictureItems.count - 1)
                    case .songs:
                        serial.selectedIndex = (serial.selectedIndex + delta).clamped(to: 0...vm.songs.count - 1)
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
