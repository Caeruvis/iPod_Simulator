//
//  RandomCover.swift
//  iPod Simulator
//
//  Created by 杨哲仁 on 2025/7/26.
//

import SwiftUI
import Combine

enum ClassicPreviewKind: Equatable {
    case music
    case video
    case photos
    case shuffle
    case nowPlaying
}

struct RandomCoverView: View {
    @EnvironmentObject var vm: MusicPlayerViewModel

    let kind: ClassicPreviewKind

    @State private var currentIndex = 0
    @State private var motionPhase = false

    private let previewTimer = Timer.publish(every: 4, on: .main, in: .common).autoconnect()

    private var previewImages: [UIImage] {
        switch kind {
        case .music:
            return vm.albums.compactMap(\.artwork)
        case .shuffle:
            return vm.songs.compactMap(\.artwork)
        case .nowPlaying:
            guard !vm.songs.isEmpty else { return [] }
            return vm.currentSong.artwork.map { [$0] } ?? []
        case .photos:
            return loadPicturePreviews()
        case .video:
            return []
        }
    }

    var body: some View {
        GeometryReader { proxy in
            let images = previewImages

            ZStack {
                Color(white: 0.9)

                if images.isEmpty {
                    emptyPreview
                } else {
                    Image(uiImage: images[currentIndex.clamped(to: 0...images.count - 1)])
                        .resizable()
                        .scaledToFill()
                        .frame(width: proxy.size.width, height: proxy.size.height)
                        .scaleEffect(motionPhase ? 1.13 : 1.04)
                        .offset(x: motionPhase ? 5 : -5, y: motionPhase ? -3 : 3)
                        .id(currentIndex)
                        .transition(.opacity)
                        .animation(.linear(duration: 4), value: motionPhase)
                        .animation(.easeInOut(duration: 0.55), value: currentIndex)
                }
            }
            .clipped()
        }
        .onAppear {
            currentIndex = 0
            motionPhase = true
        }
        .onChange(of: kind) { _, _ in
            currentIndex = 0
            motionPhase = false
            withAnimation(.linear(duration: 4)) {
                motionPhase = true
            }
        }
        .onReceive(previewTimer) { _ in
            let imageCount = previewImages.count
            guard imageCount > 0 else { return }

            if imageCount > 1 {
                withAnimation(.easeInOut(duration: 0.55)) {
                    currentIndex = (currentIndex + 1) % imageCount
                }
            }
            motionPhase.toggle()
        }
    }

    @ViewBuilder
    private var emptyPreview: some View {
        VStack(spacing: 8) {
            Image(systemName: placeholderIcon)
                .font(.system(size: 44, weight: .light))
            Text(placeholderTitle)
                .font(.custom("MyriadPro-Regular", size: 12))
        }
        .foregroundStyle(Color(white: 0.42))
    }

    private var placeholderIcon: String {
        switch kind {
        case .music, .shuffle, .nowPlaying: return "music.note"
        case .video: return "film"
        case .photos: return "photo"
        }
    }

    private var placeholderTitle: String {
        switch kind {
        case .music: return "音乐"
        case .video: return "视频"
        case .photos: return "照片"
        case .shuffle: return "随机播放"
        case .nowPlaying: return "正在播放"
        }
    }

    private func loadPicturePreviews() -> [UIImage] {
        ["jpg", "jpeg", "png", "heic", "heif"]
            .flatMap { Bundle.main.urls(forResourcesWithExtension: $0, subdirectory: nil) ?? [] }
            .compactMap { UIImage(contentsOfFile: $0.path) }
    }
}

#Preview {
    RandomCoverView(kind: .music)
        .frame(width: 144, height: 216)
        .environmentObject(MusicPlayerViewModel())
}
