//
//  ClickWheel.swift
//  iPod Simulator
//
//  Created by 杨哲仁 on 2025/7/3.
//

import SwiftUI
import AVFoundation
import MediaPlayer

struct ClickWheel: View {
    @EnvironmentObject var vm: MusicPlayerViewModel
    @EnvironmentObject var serial: Index
    @EnvironmentObject var menuCase: MenuCase
    @EnvironmentObject var menuController: MenuController
    @EnvironmentObject var menuButton: MenuButton
    
    @GestureState private var isPressed = false
    
    @State private var modeStep: Int = 0
    @State private var didTriggerDown = false
    @State private var lastAngle: CGFloat = 0
    @State private var counter: CGFloat = 0
    
    let volumeController = VolumeController()
    var onRotate: ((Int) -> Void)? = nil
    
    private let feedbackGenerator = UIImpactFeedbackGenerator(style: .light)
    
    var body: some View {
        if vm.songs.isEmpty {
            ProgressView("正在载入...")
                .task { vm.loadSongs() }
        } else {
            ZStack {
                GeometryReader { geometry in
                    //TOFIX: 旋转时偶尔会有跳动，可能是因为角度计算不够精确导致的，可以尝试增加一个平滑过渡来减少跳动感
                    Circle()
                        .frame(width: geometry.size.width, height: geometry.size.width)
                        .foregroundColor(Color.white)
                        .gesture(DragGesture()
                            .onChanged { v in
                                var angle = atan2(v.location.x - geometry.size.width / 2,
                                                  geometry.size.width / 2 - v.location.y) * 180 / .pi
                                if angle < 0 { angle += 360 }
                                
                                let delta = self.lastAngle - angle
                                self.lastAngle = angle
                                
                                if abs(delta) < 20 {
                                    self.counter += delta
                                }
                                
                                if self.counter > 15 || self.counter < -15 {
                                    feedbackGenerator.impactOccurred()
                                }
                                if self.counter > 20 {
                                    AudioServicesPlaySystemSound (1104)
                                    onRotate?(-1)
                                    self.counter = 0
                                } else if self.counter < -20 {
                                    AudioServicesPlaySystemSound (1104)
                                    onRotate?(1) // 向右转
                                    self.counter = 0
                                }
                            }
                            .onEnded { _ in
                                self.counter = 0
                            }
                        )
                }
                .frame(width: 230, height: 230)
                .shadow(color: .gray, radius: 1)

                Circle()
                    .fill(Color(.silver))
                    .frame(width: 90, height: 90)
                    .overlay(
                        Group {
                            if isPressed {
                                Circle()
                                    .stroke(Color.white.opacity(0.5), lineWidth: 4)
                                    .blur(radius: 4)
                                    .offset(x: -2, y: -2)
                                    .mask(Circle().fill(LinearGradient(
                                        gradient: Gradient(colors: [.clear, .button]),
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing)))
                                Circle()
                                    .stroke(Color.black.opacity(0.2), lineWidth: 4)
                                    .blur(radius: 4)
                                    .offset(x: 2, y: 2)
                                    .mask(Circle().fill(LinearGradient(
                                        gradient: Gradient(colors: [.button, .clear]),
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing)))
                                
                            } else {
                                Circle()
                                    .fill(Color(.silver))
                                    .frame(width: 90, height: 90)
                            }
                        }
                    )
                    .animation(.easeInOut(duration: 0.15), value: isPressed)
                    .gesture(
                        DragGesture(minimumDistance: 0)
                            .updating($isPressed) { _, state, _ in
                                if !state {
                                    feedbackGenerator.prepare()
                                    feedbackGenerator.impactOccurred()
                                    didTriggerDown = true
                                }
                                state = true
                            }
                            .onEnded { _ in
                                feedbackGenerator.prepare()
                                feedbackGenerator.impactOccurred()
                                didTriggerDown = false
                                
                                menuController.handleTap()
                            }
                    )
                
                VStack(spacing: 60) {
                    HapticButton(action: {
                        menuButton.handleTap()
                    }) {
                        Text("MENU")
                            .foregroundStyle(.button)
                            .font(.custom("MyriadPro-Regular", size: 15))
                            .padding(10)
                            .background(Color.clear)
                    }
                    
                    HStack(spacing: 140) {
                        HapticButton(action: vm.previousSong) {
                            Image(systemName: "backward.end.alt.fill")
                                .font(.system(size: 15))
                                .foregroundStyle(.button)
                                .padding(10)
                                .background(Color.clear)
                        }
                        .contentShape(Rectangle())
                        
                        HapticButton(action: vm.nextSong) {
                            Image(systemName: "forward.end.alt.fill")
                                .font(.system(size: 15))
                                .foregroundStyle(.button)
                                .padding(10)
                                .background(Color.clear)
                        }
                        .contentShape(Rectangle())
                    }
                    HapticButton(action: vm.playPause) {
                        Image(systemName: "playpause.fill")
                            .font(.system(size: 15))
                            .foregroundStyle(.button)
                            .padding(10)
                            .background(Color.clear)
                    }
                    .contentShape(Circle())
                }
            }
        }
    }
    
    private func handleRotate(direction: Int) {
            if menuCase.menuState == .nowPlaying {
                if direction > 0 {
                    volumeController.increaseVolume()
                } else {
                    volumeController.decreaseVolume()
                }
            } else {
                withAnimation {
                    let newIndex = serial.selectedIndex + direction
                    serial.selectedIndex = max(0, newIndex)
                }
            }
        }
}

#Preview {
    let vm = MusicPlayerViewModel()
    
    ContentView()
        .environmentObject(vm)
}
