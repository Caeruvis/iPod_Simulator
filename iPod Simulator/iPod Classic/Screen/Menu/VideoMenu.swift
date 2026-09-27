//
//  VideoMenu.swift
//  iPod Simulator
//
//  Created by 杨哲仁 on 2025/9/7.
//

import SwiftUI
import AVFoundation
import UIKit

struct VideoView: View {
    @EnvironmentObject var menuController: MenuController
    @StateObject private var batteryMonitor = BatteryMonitor()

    @State private var videoPlayer: AVPlayer?
    @State private var controlsVisible = false
    @State private var videoIsPlaying = false
    @State private var hideControlsTask: Task<Void, Never>?

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 4), count: 4)

    var body: some View {
        ZStack {
            if menuController.menuCase.isPlaying {
                videoPlayback
            } else {
                videoLibrary
            }
        }
        .frame(width: 288, height: 216)
        .clipped()
        .onAppear {
            menuController.menuCase.videoItems = loadVideosFromBundle()
            installCenterButtonAction()
        }
        .onChange(of: menuController.menuCase.isPlaying) { _, isPlaying in
            if !isPlaying {
                stopVideo()
            }
        }
        .onDisappear(perform: stopVideo)
    }

    private var videoLibrary: some View {
        VStack(spacing: 0) {
            TopBarView(currentMenuTitle: "视频")

            ScrollView {
                LazyVGrid(columns: columns, spacing: 4) {
                    ForEach(menuController.menuCase.videoItems.indices, id: \.self) { index in
                        VideoThumbnailView(url: menuController.menuCase.videoItems[index])
                            .aspectRatio(1, contentMode: .fill)
                            .clipped()
                            .overlay {
                                RoundedRectangle(cornerRadius: 3)
                                    .stroke(
                                        menuController.serial.selectedIndex == index ? Color.blue : .clear,
                                        lineWidth: 3
                                    )
                            }
                            .onTapGesture {
                                menuController.serial.selectedIndex = index
                            }
                    }
                }
                .padding(4)
            }
            .frame(height: 192)
        }
        .background(Color.white)
    }

    private var videoPlayback: some View {
        ZStack {
            Color.black

            ClassicVideoSurface(player: videoPlayer)

            if controlsVisible {
                VStack(spacing: 0) {
                    videoTopBar
                        .transition(.move(edge: .top))

                    Spacer()

                    videoBottomBar
                        .transition(.move(edge: .bottom))
                }
            }
        }
    }

    private var videoTopBar: some View {
        HStack(spacing: 7) {
            Text(menuController.menuCase.currentVideo?.deletingPathExtension().lastPathComponent ?? "视频")
                .font(.custom("MyriadPro-Regular", size: 12))
                .foregroundStyle(.white)
                .lineLimit(1)

            Spacer(minLength: 4)

            Image(systemName: videoIsPlaying ? "pause.fill" : "play.fill")
                .font(.system(size: 10))
                .foregroundStyle(.white)

            BatteryIcon(
                monitor: batteryMonitor,
                level: CGFloat(batteryMonitor.batteryLevel),
                isLowPowerMode: batteryMonitor.isLowPowerMode
            )
            .scaleEffect(0.72)
            .frame(width: 23)
        }
        .padding(.horizontal, 7)
        .frame(height: 27)
        .background(Color.black.opacity(0.76))
    }

    private var videoBottomBar: some View {
        TimelineView(.periodic(from: .now, by: 0.25)) { _ in
            let current = videoPlayer?.currentTime().seconds ?? 0
            let duration = videoPlayer?.currentItem?.duration.seconds ?? 0
            let safeCurrent = current.isFinite ? max(current, 0) : 0
            let safeDuration = duration.isFinite ? max(duration, 0) : 0
            let progress = safeDuration > 0 ? safeCurrent / safeDuration : 0

            VStack(spacing: 3) {
                GeometryReader { proxy in
                    ZStack(alignment: .leading) {
                        Rectangle().fill(Color.white.opacity(0.32))
                        Rectangle()
                            .fill(Color.white)
                            .frame(width: proxy.size.width * progress)
                    }
                }
                .frame(height: 5)

                HStack {
                    Text(formatTime(safeCurrent))
                    Spacer()
                    Text("-" + formatTime(max(safeDuration - safeCurrent, 0)))
                }
                .font(.system(size: 9, design: .monospaced))
                .foregroundStyle(.white)
            }
            .padding(.horizontal, 9)
            .padding(.vertical, 5)
            .frame(height: 31)
            .background(Color.black.opacity(0.76))
        }
    }

    private func installCenterButtonAction() {
        menuController.onTapAction = { selectedIndex in
            if menuController.menuCase.isPlaying {
                if controlsVisible {
                    togglePlayPause()
                } else {
                    revealControls()
                }
            } else {
                playVideo(at: selectedIndex)
            }
        }
    }

    private func playVideo(at index: Int) {
        guard menuController.menuCase.videoItems.indices.contains(index) else { return }
        let url = menuController.menuCase.videoItems[index]
        let player = AVPlayer(url: url)

        videoPlayer = player
        menuController.menuCase.currentVideo = url
        menuController.menuCase.isPlaying = true
        videoIsPlaying = true
        player.play()
        revealControls()
    }

    private func togglePlayPause() {
        guard let player = videoPlayer else { return }

        if videoIsPlaying {
            player.pause()
            videoIsPlaying = false
        } else {
            player.play()
            videoIsPlaying = true
        }
        revealControls()
    }

    private func revealControls() {
        withAnimation(ClassicMotion.videoControls) {
            controlsVisible = true
        }

        hideControlsTask?.cancel()
        hideControlsTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(2.5))
            guard !Task.isCancelled else { return }
            withAnimation(ClassicMotion.videoControls) {
                controlsVisible = false
            }
        }
    }

    private func stopVideo() {
        hideControlsTask?.cancel()
        videoPlayer?.pause()
        videoPlayer = nil
        videoIsPlaying = false
        controlsVisible = false
    }

    private func loadVideosFromBundle() -> [URL] {
        ["mp4", "mov", "m4v", "avi", "mkv"]
            .flatMap { Bundle.main.urls(forResourcesWithExtension: $0, subdirectory: nil) ?? [] }
    }

    private func formatTime(_ time: TimeInterval) -> String {
        let seconds = Int(time.rounded(.down))
        return String(format: "%d:%02d", seconds / 60, seconds % 60)
    }
}

private struct ClassicVideoSurface: UIViewRepresentable {
    let player: AVPlayer?

    func makeUIView(context: Context) -> PlayerSurfaceView {
        PlayerSurfaceView()
    }

    func updateUIView(_ uiView: PlayerSurfaceView, context: Context) {
        uiView.player = player
    }

    final class PlayerSurfaceView: UIView {
        override static var layerClass: AnyClass { AVPlayerLayer.self }

        var playerLayer: AVPlayerLayer {
            layer as! AVPlayerLayer
        }

        var player: AVPlayer? {
            get { playerLayer.player }
            set {
                playerLayer.player = newValue
                playerLayer.videoGravity = .resizeAspect
            }
        }
    }
}

struct VideoThumbnailView: View {
    let url: URL

    var body: some View {
        if let image = thumbnail(for: url) {
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color.gray)
                .clipped()
        } else {
            Color.gray
        }
    }

    private func thumbnail(for url: URL) -> UIImage? {
        let asset = AVAsset(url: url)
        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: 200, height: 200)
        generator.requestedTimeToleranceBefore = .zero
        generator.requestedTimeToleranceAfter = .zero

        do {
            let cgImage = try generator.copyCGImage(at: .zero, actualTime: nil)
            return cropToSquare(image: UIImage(cgImage: cgImage))
        } catch {
            return nil
        }
    }

    private func cropToSquare(image: UIImage) -> UIImage {
        let size = min(image.size.width, image.size.height)
        let cropRect = CGRect(
            x: (image.size.width - size) / 2,
            y: (image.size.height - size) / 2,
            width: size,
            height: size
        )
        guard let cgImage = image.cgImage?.cropping(to: cropRect) else { return image }
        return UIImage(cgImage: cgImage)
    }
}
