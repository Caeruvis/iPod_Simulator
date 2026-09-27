//
//  Menu.swift
//  iPod Simulator
//
//  Created by 杨哲仁 on 2025/7/7.
//

import SwiftUI
import UIKit
import Foundation

// MARK: - 主菜单视图
struct MainMenuView: View {
    @EnvironmentObject var vm: MusicPlayerViewModel
    @EnvironmentObject var serial: Index
    @EnvironmentObject var menuCase: MenuCase
    @EnvironmentObject var menuController: MenuController
    @StateObject var monitor = BatteryMonitor()
    @StateObject private var batteryMonitor = BatteryMonitor()
    @State private var splitMenuSettled = true
    
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 1)
                .fill(Color.white)
                .frame(width: 288, height: 216)

            currentPage

            if let letter = menuCase.fastScrollLetter {
                Text(letter)
                    .font(.custom("MyriadPro-Regular", size: 54))
                    .foregroundStyle(.white)
                    .frame(width: 92, height: 92)
                    .background(Color.black.opacity(0.72))
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                    .transition(.opacity)
                    .zIndex(2_000)
            }
        }
        .frame(width: 288, height: 216)
        .clipShape(RoundedRectangle(cornerRadius: 1))
        .onChange(of: menuCase.menuState) { _, newState in
            guard newState == .music, menuCase.isMergingFromCoverFlow else { return }
            splitMenuSettled = false
            DispatchQueue.main.async {
                withAnimation(ClassicMotion.menuTransition) {
                    splitMenuSettled = true
                }
            }
        }
    }

    @ViewBuilder
    private var currentPage: some View {
        switch menuCase.menuState {
        case .root, .music, .random:
            splitMenuPage(items: currentSplitMenuItems, preview: currentSplitPreviewKind)
        case .songs:
            VStack(spacing: 0) {
                TopBarView(currentMenuTitle: currentMenuTitle)
                Allsongs()
            }
        case .nowPlaying:
            VStack(spacing: 0) {
                TopBarView(currentMenuTitle: currentMenuTitle)
                MusicPlaying(vm: vm)
            }
        case .video:
            VideoView()
        case .picture:
            VStack(spacing: 0) {
                TopBarView(currentMenuTitle: currentMenuTitle)
                PictureView()
            }
        case .coverflow:
            VStack(spacing: 0) {
                TopBarView(currentMenuTitle: currentMenuTitle)
                CoverFlowEffect()
                    .environmentObject(menuController)
            }
        }
    }

    private func splitMenuPage(items: [String], preview: ClassicPreviewKind) -> some View {
        HStack(spacing: 0) {
            ZStack {
                VStack(alignment: .leading, spacing: 0) {
                    TopBarView(currentMenuTitle: currentMenuTitle)
                        .frame(width: 144)

                    menuList(items: items)
                        .frame(width: 144)
                        .frame(maxHeight: .infinity, alignment: .top)
                }
                .frame(width: 144, height: 216)
                .background(Color.white)
                .id(menuCase.menuState)
                .transition(splitMenuTransition)
            }
            .frame(width: 144, height: 216)
            .clipped()
            .zIndex(1)
            .offset(x: menuCase.isMergingFromCoverFlow && !splitMenuSettled ? -144 : 0)

            RandomCoverView(kind: preview)
                .frame(width: 144, height: 216)
                .offset(x: menuCase.isMergingFromCoverFlow && !splitMenuSettled ? 144 : 0)
        }
        .frame(width: 288, height: 216)
        .overlay(alignment: .topLeading) {
            LinearGradient(
                colors: [.black.opacity(0.22), .clear],
                startPoint: .leading,
                endPoint: .trailing
            )
            .frame(width: 4, height: 192)
            .offset(x: 144, y: 24)
            .allowsHitTesting(false)
        }
    }

    private var rootPreviewKind: ClassicPreviewKind {
        switch serial.selectedIndex {
        case 0: return .music
        case 1: return .video
        case 2: return .photos
        case 3: return .shuffle
        default: return .nowPlaying
        }
    }

    private var currentSplitMenuItems: [String] {
        switch menuCase.menuState {
        case .root:
            return menuCase.rootItems
        case .music:
            return menuCase.musicItems
        case .random:
            return menuCase.randomItems
        default:
            return []
        }
    }

    private var currentSplitPreviewKind: ClassicPreviewKind {
        switch menuCase.menuState {
        case .root:
            return rootPreviewKind
        case .music:
            return .music
        case .random:
            return .shuffle
        default:
            return .nowPlaying
        }
    }

    private var splitMenuTransition: AnyTransition {
        switch menuCase.navigationDirection {
        case .forward:
            return .asymmetric(
                insertion: .move(edge: .trailing),
                removal: .move(edge: .leading)
            )
        case .backward:
            return .asymmetric(
                insertion: .move(edge: .leading),
                removal: .move(edge: .trailing)
            )
        }
    }
    
    // MARK: - 菜单列表
    func menuList(items: [String]) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(items.indices, id: \.self) { index in
                let item = items[index]
                let isSelected = index == serial.selectedIndex
                let bgColor: AnyView = isSelected
                ? AnyView(LinearGradient(colors: [.skyblue, .blue], startPoint: .top, endPoint: .bottom))
                : AnyView(Color.white)
                
                
                HStack {
                    Text(item)
                        .font(.custom("MyriadPro-Regular",size: 15))
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .foregroundColor(isSelected ? .white : .black)
                    
                    Spacer()
                    
                    if isSelected {
                        Image(systemName: "chevron.right")
                            .foregroundColor(.white)
                    }
                }
                .padding(.horizontal, 5)
                .frame(height: 24)
                .background(bgColor)
            }
            .onAppear {
                menuController.onTapAction = { index in
                    handleTap(index: index)
                }
            }
        }
        .onAppear {
            serial.selectedIndex = 0
        }
    }
    
    // MARK: 全屏菜单
    func fullScreenMenu() -> some View {
        VStack(alignment: .leading) {
            ScrollView {
                ForEach(0..<15, id: \.self) { i in
                    let isSelected = i == serial.selectedIndex
                    HStack(alignment: .top) {
                        Rectangle()
                            .fill(Color.gray)
                            .frame(width: 40, height: 40)
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Title")
                                .font(.body)
                                .lineLimit(1)
                                .truncationMode(.tail)
                            Text("Artist - Album")
                                .font(.caption)
                                .foregroundColor(.gray)
                        }
                        Spacer()
                        if isSelected {
                            Image(systemName: "chevron.right")
                                .foregroundColor(.white)
                        }
                    }
                    .padding(.horizontal)
                    .frame(height: 48)
                }
            }
        }
        .onAppear {
            serial.selectedIndex = 0
        }
        .frame(width: 288, height: 216)
    }
    
    var currentMenuTitle: String {
        switch menuCase.menuState {
        case .root: return "iPod"
        case .music: return "音乐"
        case .songs: return "歌曲"
        case .nowPlaying: return "正在播放"
        case .video: return "视频"
        case .picture: return "图片"
        case .random: return "随机播放"
        case .coverflow: return "Cover Flow"
        }
    }
    
    func handleTap(index: Int) {
        if menuCase.menuState == .root {
            switch index {
            case 0: menuCase.navigate(to: .music)
            case 1: menuCase.navigate(to: .video)
            case 2: menuCase.navigate(to: .picture)
            case 3: menuCase.navigate(to: .random)
            case 4: menuCase.navigate(to: .nowPlaying)
            default: break
            }
        } else if menuCase.menuState == .music {
            switch index {
            case 0:
                menuCase.selectedIndex = 0
                menuCase.coverFlowSongIndex = 0
                menuCase.isCoverFlowAlbumOpen = false
                menuCase.navigate(to: .coverflow)
            case 1: menuCase.navigate(to: .songs)
            default: break
            }
        } else if menuCase.menuState == .random {
            switch index {
            case 0: vm.playbackMode = .shuffle
            case 1: vm.playbackMode = .repeatAll
            default: break
            }
        }
    }
}

#Preview() {
    let vm = MusicPlayerViewModel()
    
    ContentView()
        .environmentObject(vm)
}
