//
//  MusicPlaying.swift
//  iPod Simulator
//
//  Created by 杨哲仁 on 2025/7/9.
//

import SwiftUI
import AVFoundation
import MediaPlayer

struct SystemVolume: UIViewRepresentable {
    func makeUIView(context: Context) -> MPVolumeView {
        let volume = MPVolumeView()
        volume.setVolumeThumbImage(UIImage(systemName: "circle.fill"), for: .highlighted)
        return volume
    }

    func updateUIView(_ uiView: MPVolumeView, context: Context) {}
}

struct MusicPlaying: View {
    @StateObject private var volumeObserver = VolumeObserver()
    @State private var isAdjustingVolume = false
    @State private var volumeTimer: Timer?
    
    @ObservedObject var vm: MusicPlayerViewModel
    @State private var volumeLevel: Float = AVAudioSession.sharedInstance().outputVolume
    @State private var localVolume: Float = 1.0

    var body: some View {
        ZStack(alignment: .topTrailing) {
            LazyVStack(spacing: 10) {
                if vm.songs.isEmpty {
                    ProgressView("正在载入...")
                        .task { vm.loadSongs() }
                } else {
                    HStack {
                        Spacer()
                        Image(systemName: vm.playbackMode.iconName)
                            .font(.caption)
                            .foregroundColor(.gray)
                    }
                    
                    HStack(alignment: .center, spacing: 10) {
                        if let artwork = vm.currentSong.artwork {
                            ZStack() {
                                Image(uiImage: artwork)
                                    .resizable()
                                    .frame(width: 100, height:100)
                                Image(uiImage: artwork)
                                    .resizable()
                                    .frame(width:100, height:100)
                                    .scaleEffect(y: -1)
                                    .mask {
                                        Rectangle()
                                            .fill(
                                                .linearGradient(colors: [
                                                    .white.opacity(0.3),
                                                    .white.opacity(0.1),
                                                    .white.opacity(0),
                                                ] + Array(repeating: Color.clear, count: 7), startPoint: .top, endPoint: .bottom)
                                            )
                                    }
                                    .overlay(
                                        Rectangle()
                                            .fill(Color.white)
                                            .frame(height: 40)
                                    )
                                    .offset(y: 100)
                            }
                            .rotation3DEffect(.degrees(15), axis: (x: 0, y: 1, z: 0))
                        } else {
                            ZStack() {
                                Image(systemName: "music.note")
                                    .resizable()
                                    .frame(width: 100, height:100)
                                    .foregroundStyle(.gray.opacity(0.5))
                                Image(systemName: "music.note")
                                    .resizable()
                                    .frame(width:100, height:100)
                                    .foregroundStyle(.gray.opacity(0.5))
                                    .scaleEffect(y: -1)
                                    .mask {
                                        Rectangle()
                                            .fill(
                                                .linearGradient(colors: [
                                                    .white.opacity(0.3),
                                                    .white.opacity(0.1),
                                                    .white.opacity(0),
                                                ] + Array(repeating: Color.clear, count: 7), startPoint: .top, endPoint: .bottom)
                                            )
                                    }
                                    .overlay(
                                        Rectangle()
                                            .fill(Color.white)
                                            .frame(height: 40)
                                    )
                                    .offset(y: 100)
                            }
                            .rotation3DEffect(.degrees(30), axis: (x: 0, y: 1, z: 0))
                        }
                        
                        VStack(alignment: .leading, spacing: 6) {
                            MarqueeText(text: vm.currentSong.name)
                                .foregroundStyle(.black)
                                .font(.title2)
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                            
                            Text(vm.currentSong.artist)
                                .font(.subheadline)
                                .foregroundColor(.gray)
                                .lineLimit(1)
                            
                            Text(vm.currentSong.album)
                                .font(.subheadline)
                                .foregroundColor(.gray)
                                .lineLimit(1)
                            
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    
                    if isAdjustingVolume {
                        VolumeBarView(volume: volumeObserver.volume)
                            .frame(width: 250, height: 20)
                            .transition(.opacity)
                            .padding(.horizontal)
                    } else {
                        ProgressBarView(currentTime: vm.currentTime, duration: vm.duration)
                            .frame(width: 250, height: 20)
                            .transition(.opacity)
                            .padding(.horizontal)
                    }
                }
            }
            .animation(.easeInOut, value: isAdjustingVolume)
            .frame(width: 250)
            .padding()
        }
    }
    
    func startAdjustVolume() {
        isAdjustingVolume = true
        volumeTimer?.invalidate()
        volumeTimer = Timer.scheduledTimer(withTimeInterval: 2, repeats: false) { _ in
            withAnimation {
                isAdjustingVolume = false
            }
        }
    }
}

struct ProgressBarView: View {
    var currentTime: TimeInterval
    var duration: TimeInterval
    
    private var remainingTime: TimeInterval {
        max(duration - currentTime, 0)
    }

    private func format(_ time: TimeInterval) -> String {
        let minutes = Int(time) / 60
        let seconds = Int(time) % 60
        return String(format: "%02d:%02d", minutes, seconds)
    }

    var body: some View {
        
            HStack {
                
                HStack(spacing: 8) {
                    Text(format(currentTime))
                        .font(.caption.monospacedDigit())
                        .foregroundColor(.gray)
                        .frame(width: 40)

                    GeometryReader { geo in
                        Rectangle()
                            .fill(
                                LinearGradient(
                                    gradient: Gradient(colors: [
                                        .gray.opacity(0.3),
                                        .white,
                                        .gray.opacity(0.3)
                                    ]),
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                            .frame(height: 10)
                        
                        Rectangle()
                            .fill(
                                LinearGradient(
                                    gradient: Gradient(colors: [
                                        Color(red: 0.7, green: 0.85, blue: 1.0),
                                        .blue,
                                        Color(red: 0.7, green: 0.85, blue: 1.0)
                                    ]),
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                            .frame(width: CGFloat(currentTime / max(duration, 0.0001)) * geo.size.width, height: 10)
                    }
                    .frame(width: 150, height: 8)

                    Text("-" + format(remainingTime))
                        .font(.caption.monospacedDigit())
                        .foregroundColor(.gray)
                        .frame(width: 40, alignment: .trailing)
                }
            .offset(y: 10)
        }
        .frame(height: 20)
    }
}

struct ProgressBarContainerView: View {
    @State private var currentPage: Int = 0  // 0: 无页面，1: 第1页，2: 第2页

    var body: some View {
        ZStack {
            ProgressBarView(currentTime: 65, duration: 200)

            if currentPage == 1 {
                SlideInView(text: "第 1 页")
            } else if currentPage == 2 {
                SlideInView(text: "第 2 页")
            }

            VStack {
                Spacer()
                HStack {
                    Spacer()
                    Button(action: {
                        withAnimation {
                            // 在 0 -> 1 -> 2 -> 0 三状态间切换
                            currentPage = (currentPage + 1) % 3
                        }
                    }) {
                        Text("切换页面")
                            .padding()
                            .background(Color.blue)
                            .foregroundColor(.white)
                            .cornerRadius(8)
                            .shadow(radius: 4)
                    }
                    .padding()
                }
            }
        }
    }
}

struct VolumeBarView: View {
    var volume: Float // 0~1

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: 5)
                    .fill(Color.gray.opacity(0.3))
                    .frame(height: 8)
                RoundedRectangle(cornerRadius: 5)
                    .fill(Color.blue)
                    .frame(width: CGFloat(volume) * geo.size.width, height: 8)
            }
        }
    }
}

struct SlideInView: View {
    var text: String

    var body: some View {
        GeometryReader { geo in
            VStack {
                Spacer()
                HStack {
                    Spacer()
                    Text(text)
                        .frame(width: 200, height: 100)
                        .background(Color.white)
                        .cornerRadius(12)
                        .shadow(radius: 4)
                        .transition(.move(edge: .trailing))
                        .padding()
                }
            }
        }
    }
}

#Preview {
    let vm = MusicPlayerViewModel()
    
//    ContentView()
    MusicPlaying(vm: vm)
        .environmentObject(vm)
}
