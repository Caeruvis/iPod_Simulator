//
//  VideoMenu.swift
//  iPod Simulator
//
//  Created by 杨哲仁 on 2025/9/7.
//

import SwiftUI
import AVFoundation
import AVKit

struct VideoView: View {
    @EnvironmentObject var menuController: MenuController
    @State private var videoPlayer: AVPlayer? = nil
    
    let columns = Array(repeating: GridItem(.flexible(), spacing: 4), count: 4)
    
    var body: some View {
        ZStack {
            // 缩略图界面
            if !menuController.menuCase.isPlaying {
                ScrollView {
                    LazyVGrid(columns: columns, spacing: 4) {
                        ForEach(menuController.menuCase.videoItems.indices, id: \.self) { index in
                            VideoThumbnailView(url: menuController.menuCase.videoItems[index])
                                .aspectRatio(1, contentMode: .fill)
                                .clipped()
                                .overlay(
                                    RoundedRectangle(cornerRadius: 4)
                                        .stroke(menuController.serial.selectedIndex == index ? Color.blue : Color.clear, lineWidth: 3)
                                )
                                .onTapGesture {
                                    menuController.serial.selectedIndex = index
                                }
                        }
                    }
                    .padding(4)
                }
            }
            
            // 全屏视频播放
            if menuController.menuCase.isPlaying, let current = menuController.menuCase.currentVideo {
                VideoPlayer(player: videoPlayer)
                    .edgesIgnoringSafeArea(.all)
                    .onAppear {
                        videoPlayer = AVPlayer(url: current)
                        videoPlayer?.play()
                    }
            }
        }
        .onAppear {
            menuController.menuCase.videoItems = loadVideosFromBundle()
            
            // 绑定中间按钮回调
            menuController.onTapAction = { selectedIndex in
                if menuController.menuCase.isPlaying {
                    togglePlayPause()
                } else {
                    playVideo(at: selectedIndex)
                }
            }
        }
    }
    
    func loadVideosFromBundle() -> [URL] {
        let videoExtensions = ["mp4", "mov", "m4v", "avi", "mkv"]
        var urls: [URL] = []
        for ext in videoExtensions {
            if let files = Bundle.main.urls(forResourcesWithExtension: ext, subdirectory: nil) {
                urls.append(contentsOf: files)
            }
        }
        return urls
    }
    
    func playVideo(at index: Int) {
        guard menuController.menuCase.videoItems.indices.contains(index) else { return }
        let url = menuController.menuCase.videoItems[index]
        menuController.menuCase.currentVideo = url
        menuController.menuCase.isPlaying = true
        videoPlayer = AVPlayer(url: url)
        videoPlayer?.play()
    }
    
    func togglePlayPause() {
        guard let player = videoPlayer else { return }
        if player.timeControlStatus == .playing {
            player.pause()
        } else {
            player.play()
        }
    }
    
    /// Menu 按钮调用
    func handleMenuButton() {
        if menuController.menuCase.isPlaying {
            videoPlayer?.pause()
            menuController.menuCase.isPlaying = false
            menuController.menuCase.currentVideo = nil
            videoPlayer = nil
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
    
    func thumbnail(for url: URL) -> UIImage? {
        let asset = AVAsset(url: url)
        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: 200, height: 200)
        generator.requestedTimeToleranceBefore = .zero
        generator.requestedTimeToleranceAfter = .zero
        
        do {
            let cgImage = try generator.copyCGImage(at: .zero, actualTime: nil)
            let image = UIImage(cgImage: cgImage)
            return cropToSquare(image: image)
        } catch {
            return nil
        }
    }
    
    func cropToSquare(image: UIImage) -> UIImage {
        let size = min(image.size.width, image.size.height)
        let x = (image.size.width - size) / 2
        let y = (image.size.height - size) / 2
        let cropRect = CGRect(x: x, y: y, width: size, height: size)
        if let cgImage = image.cgImage?.cropping(to: cropRect) {
            return UIImage(cgImage: cgImage)
        }
        return image
    }
}
