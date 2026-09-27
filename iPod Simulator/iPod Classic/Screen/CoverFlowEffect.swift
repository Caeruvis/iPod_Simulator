//
//  CoverFlowEffect.swift
//  iPod Simulator
//
//  Created by 杨哲仁 on 2025/7/3.
//

import SwiftUI

struct CoverFlowEffect: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @EnvironmentObject var menuCase: MenuCase
    @EnvironmentObject var vm: MusicPlayerViewModel
    @EnvironmentObject var menuController: MenuController

    // Apple 未公开几何参数；这些值按 288 × 192 屏幕比例保留为可调估计值。
    private let coverSize: CGFloat = 96
    private let openCardWidth: CGFloat = 214
    private let openCardHeight: CGFloat = 150

    private var selectedAlbumIndex: Int {
        guard !vm.albums.isEmpty else { return 0 }
        return menuCase.selectedIndex.clamped(to: 0...vm.albums.count - 1)
    }

    private var browseAnimation: Animation {
        reduceMotion ? .linear(duration: 0.01) : ClassicMotion.coverBrowse
    }

    private var openAnimation: Animation {
        reduceMotion ? .linear(duration: 0.01) : ClassicMotion.coverOpen
    }

    var body: some View {
        ZStack {
            Color.white

            if vm.albums.isEmpty {
                VStack(spacing: 7) {
                    Image(systemName: "music.note")
                        .font(.system(size: 32, weight: .light))
                    Text("没有可显示的专辑")
                        .font(.custom("MyriadPro-Regular", size: 12))
                }
                .foregroundStyle(.gray)
            } else {
                ForEach(Array(vm.albums.enumerated()), id: \.element.id) { index, album in
                    albumCard(album, at: index)
                }
            }
        }
        .frame(width: 288, height: 192)
        .clipped()
        .onAppear(perform: installTapAction)
        .onChange(of: vm.albums.count) { _, albumCount in
            guard albumCount > 0 else {
                menuCase.selectedIndex = 0
                menuCase.isCoverFlowAlbumOpen = false
                return
            }
            menuCase.selectedIndex = menuCase.selectedIndex.clamped(to: 0...albumCount - 1)
        }
    }

    @ViewBuilder
    private func albumCard(_ album: AlbumGroup, at index: Int) -> some View {
        let relativeIndex = index - selectedAlbumIndex
        let distance = abs(relativeIndex)
        let isSelected = relativeIndex == 0
        let isOpen = isSelected && menuCase.isCoverFlowAlbumOpen
        let sideRotation = relativeIndex < 0 ? 58.0 : -58.0
        let rotation = isOpen ? 180.0 : (isSelected ? 0.0 : sideRotation)

        ZStack {
            albumFront(album, isSelected: isSelected)
                .opacity(isOpen ? 0 : 1)

            albumBack(album)
                .rotation3DEffect(.degrees(180), axis: (x: 0, y: 1, z: 0))
                .opacity(isOpen ? 1 : 0)
        }
        .frame(
            width: isOpen ? openCardWidth : coverSize,
            height: isOpen ? openCardHeight : 158
        )
        .rotation3DEffect(
            .degrees(rotation),
            axis: (x: 0, y: 1, z: 0),
            perspective: 0.58
        )
        .scaleEffect(isOpen ? 1 : (isSelected ? 1.08 : 0.9))
        .offset(
            x: menuCase.isCoverFlowAlbumOpen && !isSelected
                ? (relativeIndex < 0 ? -190 : 190)
                : horizontalOffset(for: relativeIndex),
            y: isOpen ? 0 : -3
        )
        .opacity(menuCase.isCoverFlowAlbumOpen && !isSelected ? 0 : 1)
        .zIndex(isOpen ? 1_000 : Double(vm.albums.count - distance))
        .animation(openAnimation, value: menuCase.isCoverFlowAlbumOpen)
        .animation(browseAnimation, value: menuCase.selectedIndex)
    }

    private func horizontalOffset(for relativeIndex: Int) -> CGFloat {
        guard relativeIndex != 0 else { return 0 }
        let direction: CGFloat = relativeIndex < 0 ? -1 : 1
        let queueSpacing = CGFloat(max(abs(relativeIndex) - 1, 0)) * 23
        return direction * (66 + queueSpacing)
    }

    private func albumFront(_ album: AlbumGroup, isSelected: Bool) -> some View {
        VStack(spacing: 0) {
            artworkView(album.artwork)
                .frame(width: coverSize, height: coverSize)
                .overlay {
                    Rectangle()
                        .stroke(Color.black.opacity(0.14), lineWidth: 0.6)
                }
                .shadow(color: .black.opacity(0.42), radius: 3, y: 2)

            artworkView(album.artwork)
                .frame(width: coverSize, height: coverSize)
                .scaleEffect(x: 1, y: -1)
                .mask {
                    LinearGradient(
                        colors: [.white.opacity(0.3), .clear],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                }
                .frame(height: 22, alignment: .top)
                .clipped()

            VStack(spacing: 0) {
                Text(album.name)
                    .foregroundStyle(.black)
                Text(album.artist)
                    .foregroundStyle(.gray)
            }
            .font(.custom("MyriadPro-Regular", size: 10.5))
            .lineLimit(1)
            .truncationMode(.tail)
            .frame(width: 178)
            .opacity(isSelected ? 1 : 0)
        }
        .frame(width: coverSize, height: 158, alignment: .top)
    }

    private func albumBack(_ album: AlbumGroup) -> some View {
        VStack(spacing: 0) {
            VStack(spacing: 0) {
                Text(album.name)
                    .font(.custom("MyriadPro-Regular", size: 13))
                    .fontWeight(.semibold)
                    .foregroundStyle(.black)
                    .lineLimit(1)
                Text(album.artist)
                    .font(.custom("MyriadPro-Regular", size: 10))
                    .foregroundStyle(.gray)
                    .lineLimit(1)
            }
            .padding(.horizontal, 8)
            .frame(height: 34)
            .frame(maxWidth: .infinity)
            .background(
                LinearGradient(
                    colors: [.white, Color(white: 0.83)],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )

            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(Array(album.songIndices.enumerated()), id: \.offset) { listIndex, songIndex in
                            songRow(
                                vm.songs[songIndex],
                                number: listIndex + 1,
                                isSelected: listIndex == menuCase.coverFlowSongIndex
                            )
                            .id(listIndex)
                        }
                    }
                }
                .scrollIndicators(.hidden)
                .onChange(of: menuCase.coverFlowSongIndex) { _, newIndex in
                    withAnimation(.linear(duration: 0.1)) {
                        proxy.scrollTo(newIndex, anchor: .center)
                    }
                }
            }
        }
        .frame(width: openCardWidth, height: openCardHeight)
        .background(Color.white)
        .clipShape(RoundedRectangle(cornerRadius: 3))
        .overlay {
            RoundedRectangle(cornerRadius: 3)
                .stroke(Color.black.opacity(0.3), lineWidth: 0.8)
        }
        .shadow(color: .black.opacity(0.45), radius: 6, y: 3)
    }

    private func songRow(_ song: Song, number: Int, isSelected: Bool) -> some View {
        HStack(spacing: 5) {
            Text("\(number)")
                .frame(width: 14, alignment: .trailing)
                .foregroundStyle(isSelected ? .white : .gray)

            Text(song.name)
                .lineLimit(1)
                .truncationMode(.tail)

            Spacer(minLength: 3)

            if isSelected {
                Image(systemName: "play.fill")
                    .font(.system(size: 7))
            }
        }
        .font(.custom("MyriadPro-Regular", size: 10.5))
        .foregroundStyle(isSelected ? .white : .black)
        .padding(.horizontal, 6)
        .frame(height: 23)
        .background {
            if isSelected {
                LinearGradient(
                    colors: [.skyblue, .blue],
                    startPoint: .top,
                    endPoint: .bottom
                )
            }
        }
    }

    @ViewBuilder
    private func artworkView(_ artwork: UIImage?) -> some View {
        if let artwork {
            Image(uiImage: artwork)
                .resizable()
                .scaledToFill()
                .clipped()
        } else {
            ZStack {
                LinearGradient(
                    colors: [Color(white: 0.86), Color(white: 0.58)],
                    startPoint: .top,
                    endPoint: .bottom
                )
                Image(systemName: "music.note")
                    .font(.system(size: 30, weight: .light))
                    .foregroundStyle(Color(white: 0.32))
            }
        }
    }

    private func installTapAction() {
        menuController.onTapAction = { _ in
            guard vm.albums.indices.contains(selectedAlbumIndex) else { return }
            let album = vm.albums[selectedAlbumIndex]

            if menuCase.isCoverFlowAlbumOpen {
                let listIndex = menuCase.coverFlowSongIndex
                    .clamped(to: 0...album.songIndices.count - 1)
                vm.playSong(at: album.songIndices[listIndex])
                menuCase.navigate(to: .nowPlaying)
            } else {
                menuCase.coverFlowSongIndex = 0
                withAnimation(openAnimation) {
                    menuCase.isCoverFlowAlbumOpen = true
                }
            }
        }
    }
}

#Preview {
    let serial = Index()
    let menuCase = MenuCase()
    let menuController = MenuController(serial: serial, menuCase: menuCase)

    CoverFlowEffect()
        .environmentObject(MusicPlayerViewModel())
        .environmentObject(menuCase)
        .environmentObject(menuController)
}
