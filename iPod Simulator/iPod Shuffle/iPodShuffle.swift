//
//  iPod_Sfl.swift
//  iPod Simulator
//
//  Created by 杨哲仁 on 2025/6/17.
//

import SwiftUI
import MediaPlayer
import UIKit
import AVFoundation

enum PlayMode: CaseIterable {
    case repeatAll, repeatOne, shuffle

    var iconName: String {
        switch self {
        case .repeatAll: return "repeat"
        case .repeatOne: return "repeat.1"
        case .shuffle: return "shuffle"
        }
    }

    var soundName: String {
        switch self {
        case .repeatAll: return "repeatMode"
        case .repeatOne: return "repeatOneMode"
        case .shuffle: return "shuffleMode"
        }
    }
}

struct iPodShuffle: View {
    @EnvironmentObject var vm: MusicPlayerViewModel
    @StateObject private var monitor = BatteryMonitor()
    @StateObject var notice = BatteryNotice()
    @State private var selectedMode: Int = 2
    @State private var previousMode: Int = 2
    @State private var isPressed = false
    @State private var isPlaypausePressed = false
    @State private var suppressTap = false
    @State private var tapCount = 0
    @State private var timer: Timer?
    @State private var isLongPressing = false
    @State private var isLocked = false
    @State private var audioPlayer: AVAudioPlayer?
    @State private var isFirstAppear = true
    @GestureState private var isPressing = false
    
    private let pressFeedback = UIImpactFeedbackGenerator(style: .rigid)
    private let releaseFeedback = UIImpactFeedbackGenerator(style: .medium)
    let feedbackGenerator = UIImpactFeedbackGenerator(style: .rigid)
    let volumeController = VolumeController()
    let soundPlayer = SoundPlayer()
    
    var body: some View {
        ZStack() {
            HStack(spacing: 0) {
                HapticButton(action: { guard !isLocked else { return } }) {
                    Image(systemName:"message")
                        .font(.system(size:12))
                        .frame(width:28,height:28)
                        .background(Color(UIColor.systemGray5))
                        .clipShape(Circle())
                }
                .simultaneousGesture(
                    LongPressGesture(minimumDuration: 0.5)
                        .onEnded { _ in
                            guard !isLocked else { return }
                            guard selectedMode != 2 else { return }
                            suppressTap = true
                            handleLongPress()
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                                suppressTap = false
                            }
                        }
                )
                .simultaneousGesture(
                    TapGesture()
                        .onEnded {
                            guard !isLocked else { return }
                            guard !suppressTap else { return }
                            guard selectedMode != 2 else { return }
                            handleTap()
                        }
                )
                .onLongPressGesture(minimumDuration: 0, pressing: { pressing in
                    isPressed = pressing
                }, perform: {})
                
                Picker("", selection: $selectedMode) {
                    Image(systemName:"shuffle")
                        .tag(0)
                        .font(.system(size:10))
                    Image(systemName:"repeat")
                        .tag(1)
                        .font(.system(size:10))
                    Text("OFF")
                        .tag(2)
                        .font(.custom("MyriadPro-Regular",size: 10))
                }
                .frame(width:100, height: 28)
                .pickerStyle(.segmented)
                .padding()
                .onChange(of: selectedMode) { newValue in
                    if previousMode != 2 {
                        playSound(for: newValue)
                        notice.isActive = true
                    }
                    previousMode = newValue
                    
                    switch newValue {
                    case 0:
                        vm.playbackMode = .shuffle
                    case 1:
                        vm.playbackMode = .repeatAll
                    case 2:
                        vm.fadeOutAndStop()
                        vm.restoreMusicVolume()
                    default:
                        break
                    }
                }
            }
            .onAppear {
                notice.isActive = (selectedMode != 2)
            }
            .onDisappear {
                notice.isActive = false
            }
            
            .offset(x: 100, y: -187.5)
            
            VStack(spacing: 0) {
                HStack(spacing: 0) {
                    Rectangle()
                        .fill(LinearGradient(
                            gradient:
                                Gradient(stops: [.init(color: .silver, location: 0), .init(color: .white, location: 0.48), .init(color: .white, location: 0.52), .init(color: .silver, location: 1.0)]),
                            startPoint: .leading,
                            endPoint: .trailing
                        ))
                        .frame(width: 25, height: 5)
                        .offset(y: isPressed ? 3 : 0)
                        .animation(.easeInOut(duration: 0.1), value: isPressed)
                        .offset(x: 50)
                    
                    Rectangle()
                        .fill(LinearGradient(
                            gradient:
                                Gradient(stops: [.init(color: .silver, location: 0), .init(color: .white, location: 0.48), .init(color: .white, location: 0.52), .init(color: .silver, location: 1.0)]),
                            startPoint: .leading,
                            endPoint: .trailing
                        ))
                        .frame(width: 25, height: 5)
                        .offset(x: 90 + CGFloat(selectedMode) * 20)
                        .animation(.easeInOut(duration: 0.2), value: selectedMode)
                }
                
                ZStack {
                    Rectangle()
                        .fill(LinearGradient(
                            gradient:
                                Gradient(stops: [.init(color: .gray, location: 0), .init(color: .silver, location: 0.08), .init(color: .silver, location: 0.92), .init(color: .gray, location: 1.0)]),
                            startPoint: .leading,
                            endPoint: .trailing
                        ))
                        .frame(width: 327, height: 300)
                        .shadow(radius: 5, x: 0, y: 0)
                    
                    ZStack {
                        Circle()
                            .stroke(Color.black, lineWidth: 60)
                        
                        Circle()
                            .stroke(
                                LinearGradient(
                                    gradient: Gradient(colors: [Color.white.opacity(0.5), Color.gray.opacity(0)]),
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                lineWidth: 10
                            )
                            .blur(radius: 10)
                        
                        Circle()
                            .stroke(
                                LinearGradient(
                                    gradient: Gradient(colors: [Color.white.opacity(0.5), Color.gray.opacity(0)]),
                                    startPoint: .bottomTrailing,
                                    endPoint: .topLeading
                                ),
                                lineWidth: 10
                            )
                            .blur(radius: 10)
                    }
                    .frame(width: 200, height: 200)
                    
                    HapticButton(action: {
                        guard selectedMode != 2 else { return }
                        guard !isLocked else { return }
                        volumeController.increaseVolume()
                        if !vm.isPlaying {
                            if let url = Bundle.main.url(forResource: "sn00", withExtension: "wav") {
                                do {
                                    audioPlayer = try AVAudioPlayer(contentsOf: url)
                                    audioPlayer?.prepareToPlay()
                                    audioPlayer?.play()
                                } catch {
                                    
                                }
                            }
                        }
                    }) {
                        Image(systemName:"plus")
                            .font(.system(size:24))
                            .bold()
                            .foregroundColor(.white)
                            .padding(10)
                    }
                    .offset(y: -105)
                    
                    HapticButton(action: {
                        guard selectedMode != 2 else { return }
                        guard !isLocked else { return }
                        vm.previousSong()
                        if SpeechHelper.shared.isSpeakingInfo {
                            let title = vm.currentSong.name ?? "未知歌曲"
                            let artist = vm.currentSong.artist ?? "未知作曲者"
                            let message = "\(title),\(artist)"
                            SpeechHelper.shared.speak(message)
                        }
                    }) {
                        Image(systemName:"backward.end.alt.fill")
                            .font(.system(size: 24))
                            .foregroundColor(.white)
                            .padding(10)
                    }
                    .offset(x: -105)
                    
                    
                    ZStack {
                        Circle()
                            .foregroundStyle(.silver)
                            .frame(width: 160)
                        
                        Image(systemName:"playpause.fill")
                            .font(.system(size: 24))
                            .foregroundColor(.black)
                            .padding(10)
                    }
                    .simultaneousGesture(
                        LongPressGesture(minimumDuration: 2.0)
                            .onEnded { _ in
                                isLongPressing = true
                                isLocked.toggle()
                                
                                vm.duckMusicVolume()
                                
                                if let url = Bundle.main.url(forResource: isLocked ? "sn07" : "sn06", withExtension: "wav") {
                                    do {
                                        audioPlayer = try AVAudioPlayer(contentsOf: url)
                                        audioPlayer?.prepareToPlay()
                                        audioPlayer?.play()
                                        
                                        DispatchQueue.main.asyncAfter(deadline: .now() + (audioPlayer?.duration ?? 1.0)) {
                                            vm.restoreMusicVolume()
                                        }
                                    } catch {
                                        vm.restoreMusicVolume()
                                    }
                                }
                                
                                DispatchQueue.main.asyncAfter(deadline: .now() + 0.0) {
                                    isLongPressing = false
                                }
                            }
                    )
                    .onTapGesture {
                        guard !isLongPressing else { return }
                        guard selectedMode != 2 else { return }
                        guard !isLocked else { return }

                        vm.playPause()
                    }
                    .simultaneousGesture(
                        DragGesture(minimumDistance: 0)
                            .updating($isPressing) { _, state, _ in
                                if !state {
                                    pressFeedback.prepare()
                                    pressFeedback.impactOccurred()
                                }
                                state = true
                            }
                            .onEnded { _ in
                                releaseFeedback.prepare()
                                releaseFeedback.impactOccurred()
                            }
                    )
                    
                    HapticButton(action: {
                        guard selectedMode != 2 else { return }
                        guard !isLocked else { return }
                        vm.nextSong()
                        if SpeechHelper.shared.isSpeakingInfo {
                            let title = vm.currentSong.name ?? "未知歌曲"
                            let artist = vm.currentSong.artist ?? "未知作曲者"
                            let message = "\(title),\(artist)"
                            SpeechHelper.shared.speak(message)
                        }
                    }) {
                        Image(systemName:"forward.end.alt.fill")
                            .font(.system(size: 24))
                            .foregroundColor(.white)
                            .padding(10)
                    }
                    .offset(x: 105)
                    
                    HapticButton(action: {
                        guard selectedMode != 2 else { return }
                        guard !isLocked else { return }
                        volumeController.decreaseVolume()
                        if !vm.isPlaying {
                            if let url = Bundle.main.url(forResource: "sn00", withExtension: "wav") {
                                do {
                                    audioPlayer = try AVAudioPlayer(contentsOf: url)
                                    audioPlayer?.prepareToPlay()
                                    audioPlayer?.play()
                                } catch {
                                    
                                }
                            }
                        }
                    }) {
                        Image(systemName:"minus")
                            .font(.system(size:24))
                            .bold()
                            .foregroundColor(.white)
                            .padding(10)
                    }
                    .offset(y: 105)
                }
            }
            .frame(width: 375, height: 375)
        }
    }
    
    
    func handleTap() {
        tapCount += 1
        
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: false) { _ in
            performTapAction(for: tapCount)
            tapCount = 0
        }
    }
    
    func handleLongPress() {
        isLongPressing = true
        tapCount = 0
        timer?.invalidate()
        
        if let url = Bundle.main.url(forResource: "sn01", withExtension: "wav") {
            do {
                vm.player = try AVAudioPlayer(contentsOf: url)
                vm.player?.prepareToPlay()
                vm.player?.play()
            } catch { }
        }
        
        SpeechHelper.shared.speak("所有歌曲")
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
            isLongPressing = false
        }
    }
    
    func playLongPressSound() {
        DispatchQueue.global().async {
            if let url = Bundle.main.url(forResource: "sn01", withExtension: "wav") {
                if let player = try? AVAudioPlayer(contentsOf: url) {
                    DispatchQueue.main.async { vm.player = player }
                    player.play()
                }
            }
        }
    }

    func performTapAction(for count: Int) {
        switch count {
        case 1:
            let title = vm.currentSong.name ?? "未知歌曲"
            let artist = vm.currentSong.artist ?? "未知作曲者"
            let message = "\(title),\(artist)"
            SpeechHelper.shared.speak(message)
        case 2:
            DispatchQueue.main.async {
                UIDevice.current.isBatteryMonitoringEnabled = true
                
                let battery = UIDevice.current.batteryLevel
                let level: String = {
                    switch battery {
                    case 0.75...1.0:
                        return "满"
                    case 0.5..<0.75:
                        return "百分之七十五"
                    case 0.25..<0.5:
                        return "百分之五十"
                    case 0.0..<0.25:
                        return "低"
                    case ..<0: // battery == -1.0 时
                        return "无法获取电量"
                    default:
                        return "未知"
                    }
                }()
                SpeechHelper.shared.speak("电池电量\(level)")
            }
        default:
            break
        }
    }
    
    func playSound(for mode: Int) {
        guard let filename: String = {
            switch mode {
            case 0: return "sn02"
            case 1: return "sn03"
            default: return nil
            }
        }() else {
            return
        }
        
        vm.duckMusicVolume()
        
        if let url = Bundle.main.url(forResource: filename, withExtension: "wav") {
            do {
                audioPlayer = try AVAudioPlayer(contentsOf: url)
                audioPlayer?.prepareToPlay()
                audioPlayer?.play()
                
                DispatchQueue.main.asyncAfter(deadline: .now() + (audioPlayer?.duration ?? 1.0)) {
                    vm.restoreMusicVolume()
                }
            } catch {
                vm.restoreMusicVolume()
            }
        } else {
            
        }
    }
}

#Preview {
    let vm = MusicPlayerViewModel()
    
    ContentView()
        .environmentObject(vm)
}
