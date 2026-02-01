//
//  Cover Flow.swift
//  iPod Simulator
//
//  Created by 杨哲仁 on 2025/7/3.
//

import SwiftUI
import AVFoundation
import MediaPlayer

struct CoverFlowEffect: View {
    @EnvironmentObject var menuCase: MenuCase
    @EnvironmentObject var vm: MusicPlayerViewModel
    @EnvironmentObject var menuController: MenuController
    let cardWidth: CGFloat = 100
    let spacing: CGFloat = 0
    @State private var isRotating = false
    @State private var rotationAngle: Double = 0
    @State private var showSongList = false

    private var images: [UIImage] {
        vm.songs.compactMap { $0.artwork }
    }
    
    private var songTitles: [String] {
        vm.songs.map { $0.name }
    }

    var xOffset: CGFloat {
        let offset1 = cardWidth * CGFloat(images.count) / 2
        let offset2 = cardWidth / 2
        let offset3 = menuCase.selectedIndex * Int(cardWidth)
        return offset1 - offset2 - CGFloat(offset3)
    }
    
    private let displayHeight: CGFloat = 75
    private let displayWidth: CGFloat = 75

    var body: some View {
        ZStack {
            VStack {
                HStack(spacing: spacing) {
                    ForEach(Array(images.enumerated()), id: \.offset) { index, uiImage in
                        let distance = abs(menuCase.selectedIndex - index)
                        let isCenter = index == menuCase.selectedIndex
                        let isLeft = index < menuCase.selectedIndex
                        let rotation: Double = isCenter ? 0 : (isLeft ? 40 : -40)
                        let scale: CGFloat = isCenter ? 1.6 : 1.0
                        let zIndex = Double(images.count - distance)
                        
                        VStack(spacing: 5) {
                            Rectangle()
                                .foregroundStyle(Color.gray.opacity(0.2))
                                .frame(width: cardWidth, height: cardWidth)
                                .rotation3DEffect(.degrees(rotation), axis: (0, 1, 0))
                                .scaleEffect(scale)
                                .zIndex(zIndex)
                                .animation(.easeInOut, value: menuCase.selectedIndex)
                                .overlay {
                                    Image(uiImage: uiImage)
                                        .resizable()
                                        .aspectRatio(contentMode: .fit)
                                        .rotation3DEffect(.degrees(rotation), axis: (0, 1, 0))
                                        .scaleEffect(scale)
                                        .zIndex(zIndex)
                                        .animation(.easeInOut, value: menuCase.selectedIndex)
                                }
                            
                            Text(songTitles[index])
                                .font(.custom("MyriadPro-Regular", size: 12))
                                .lineLimit(1)
                                .truncationMode(.tail)
                                .foregroundColor(isCenter ? .black : .white.opacity(1))
                                .offset(y: 30)
                        }
                        .frame(width: cardWidth)
                        .zIndex(zIndex)
                    }
                    .offset(x: xOffset)
                }
                .frame(width: UIScreen.main.bounds.width, height: 120)
                .onAppear {
                    menuController.onTapAction = { selectIndex in
                        vm.playPause()
                        menuCase.menuState = .nowPlaying
                    }
                }
                .onChange(of: menuCase.selectedIndex) { newIndex in
                    vm.currentIndex = newIndex
                }
            }
        }
        .frame(width: displayWidth, height: displayHeight)
    }
}

#Preview {
    let serial = Index()
    let menuCase = MenuCase()
    var menuController = MenuController(serial: serial, menuCase: menuCase)
    
    CoverFlowEffect()
        .environmentObject(MusicPlayerViewModel())
        .environmentObject(MenuCase())
        .environmentObject(menuController)
}
