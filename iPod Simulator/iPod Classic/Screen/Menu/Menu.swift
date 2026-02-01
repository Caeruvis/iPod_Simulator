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
    
    var body: some View {
        ZStack {
            ZStack {
                RoundedRectangle(cornerRadius: 10)
                    .fill(Color(.black))
                    .frame(width: 294.4, height: 220.8)
                RoundedRectangle(cornerRadius: 1)
                    .fill(Color(.white))
                    .frame(width: 288, height: 216)
            }
            ZStack {
                HStack(spacing: 0) {
                    switch menuCase.menuState {
                    case .root, .music, .random:
                        if menuCase.menuState == .root {
                            VStack(alignment: .leading, spacing: 0) {
                                TopBarView(currentMenuTitle: currentMenuTitle)
                                    .frame(width: 144)
                                    .environmentObject(vm)
                                
                                menuList(items: menuCase.rootItems)
                                    .frame(width: 144)
                                    .frame(maxHeight: .infinity, alignment: .top)
                            }
                        } else if menuCase.menuState == .music {
                            VStack(alignment: .leading, spacing: 0) {
                                TopBarView(currentMenuTitle: currentMenuTitle)
                                    .frame(width: 144)
                                    .environmentObject(vm)
                                
                                menuList(items: menuCase.musicItems)
                                    .frame(width: 144)
                                    .frame(maxHeight: .infinity, alignment: .top)
                            }
                        } else if menuCase.menuState == .random {
                            VStack(alignment: .leading, spacing: 0) {
                                TopBarView(currentMenuTitle: currentMenuTitle)
                                    .frame(width: 144)
                                    .environmentObject(vm)
                                
                                menuList(items: menuCase.randomItems)
                                    .frame(width: 144)
                                    .frame(maxHeight: .infinity, alignment: .top)
                            }
                        }
                        RandomCoverView()
                            .frame(width: 144, height: 216, alignment: .center)
                            .environmentObject(vm)
                    case .songs:
                        VStack(spacing: 0) {
                            Spacer()
                            
                            TopBarView(currentMenuTitle: currentMenuTitle)                            
                            Allsongs()
                        }
                    case .nowPlaying:
                        VStack(spacing: 0) {
                            TopBarView(currentMenuTitle: currentMenuTitle)
                            
                            MusicPlaying(vm: vm)
                            
                            Spacer()
                        }
                    case .video:
                        VStack(spacing: 0) {
                            TopBarView(currentMenuTitle: currentMenuTitle)
                            
                            VideoView()
                            
                            Spacer()
                        }
                    case .picture:
                        VStack(spacing: 0) {
                            TopBarView(currentMenuTitle: currentMenuTitle)
                            
                            PictureView()
                            
                            Spacer()
                        }
                    case .coverflow:
                        VStack(spacing: 0) {
                            TopBarView(currentMenuTitle: currentMenuTitle)
                            
                            Spacer()
                            
                            CoverFlowEffect()
                                .environmentObject(menuController)
                            
                            Spacer()
                        }
                    }
                }
                .frame(width: 288, height: 216)
                .clipShape(RoundedRectangle(cornerRadius: 1))
            }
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
        case .root: return "iPhone"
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
            case 0: menuCase.menuState = .music
            case 1: menuCase.menuState = .video
            case 2: menuCase.menuState = .picture
            case 3: menuCase.menuState = .random
            case 4: menuCase.menuState = .nowPlaying
            default: break
            }
        } else if menuCase.menuState == .music {
            switch index {
            case 0: menuCase.menuState = .coverflow
            case 1: menuCase.menuState = .songs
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

