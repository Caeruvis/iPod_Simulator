//
//  MusicPlayer.swift
//  iPod Simulator
//
//  Created by 杨哲仁 on 2025/7/6.
//

import SwiftUI
import AVFoundation
import MediaPlayer

struct SystemVolumeSlider: UIViewRepresentable {
    func makeUIView(context: Context) -> MPVolumeView {
        let volume = MPVolumeView()
        volume.setVolumeThumbImage(UIImage(systemName: "circle.fill"), for: .highlighted)
        return volume
    }

    func updateUIView(_ uiView: MPVolumeView, context: Context) {}
}

struct MusicPlayerView: View {
    @StateObject private var vm = MusicPlayerViewModel()
    @State private var volumeLevel: Float = AVAudioSession.sharedInstance().outputVolume
    @State private var localVolume: Float = 1.0
    @StateObject var viewModel = MusicPlayerViewModel()

    func format(_ time: TimeInterval) -> String {
        let min = Int(time) / 60
        let sec = Int(time) % 60
        return String(format: "%02d:%02d", min, sec)
    }

    var body: some View {
        VStack(spacing: 20) {
            if vm.songs.isEmpty {
                ProgressView("正在载入...")
                    .task { vm.loadSongs() }
            } else {
                if let artwork = vm.currentSong.artwork {
                    Image(uiImage: artwork)
                        .resizable()
                        .scaledToFit()
                        .frame(height: 250)
                        .cornerRadius(12)
                        .shadow(radius: 5)
                } else {
                    Image(systemName: "music.note")
                        .resizable()
                        .scaledToFit()
                        .frame(height: 150)
                        .foregroundColor(.gray.opacity(0.5))
                        .padding()
                }
                
                Text(vm.currentSong.name).font(.title2).bold()
                Text(vm.currentSong.artist).foregroundColor(.gray)
                
                Slider(value: Binding(get: {
                    vm.currentTime
                }, set: { newVal in
                    vm.seek(to: newVal)
                }), in: 0...vm.duration)
                
                HStack {
                    Text(format(vm.currentTime))
                    Spacer()
                    Text(format(vm.duration))
                }
                .font(.caption)
                .padding(.horizontal)
                
                HStack(spacing: 30) {
                    Button(action: { vm.playbackMode.toggle() }) {
                        Image(systemName: vm.playbackMode.iconName)
                            .font(.title2)
                    }
                    
                    Button(action: vm.previousSong) {
                        Image(systemName: "backward.fill").font(.title)
                    }
                    
                    Button(action: vm.playPause) {
                        Image(systemName: vm.isPlaying ? "pause.fill" : "play.fill")
                            .font(.system(size: 50))
                    }
                    
                    Button(action: vm.nextSong) {
                        Image(systemName: "forward.fill").font(.title)
                    }
                    
                    Button(action: { vm.showPlaylist.toggle() }) {
                        Image(systemName: "list.bullet")
                            .font(.title2)
                    }
                }
                .padding(.top)
                
                //音量滑块
                HStack {
                    Image(systemName: "speaker.fill")
                    SystemVolumeSlider()
                        .frame(height: 18)
                    Image(systemName: "speaker.wave.3.fill")
                }
                .padding(.horizontal)
                .padding(.bottom)
            }
        }
        .sheet(isPresented: $vm.showPlaylist) {
            PlaylistView(vm: vm)
        }
        .frame(
            maxWidth: 400,
            maxHeight: 600
        )
        .padding()
    }
}

struct PlaylistView: View {
    @ObservedObject var vm: MusicPlayerViewModel

    var body: some View {
        ZStack {
            VStack {
                GroupBox(label: Text("当前播放")) {
                    HStack {
                        if let img = vm.currentSong.artwork {
                            Image(uiImage: img)
                                .resizable().scaledToFill()
                                .frame(width: 60, height: 60).cornerRadius(8)
                        } else {
                            Image(systemName: "music.note")
                                .resizable().frame(width: 60, height: 60)
                                .foregroundColor(.gray)
                        }
                        VStack(alignment: .leading) {
                            Text(vm.currentSong.name).bold()
                            Text(vm.currentSong.artist + " - " + vm.currentSong.album)
                                .font(.caption).foregroundColor(.gray)
                        }
                    }
                }
                .cornerRadius(25)
                
                List(vm.songs) { song in
                    HStack {
                        if let img = song.artwork {
                            Image(uiImage: img)
                                .resizable().scaledToFill()
                                .frame(width: 50, height: 50).cornerRadius(6)
                        } else {
                            Image(systemName: "music.note")
                                .resizable().frame(width: 50, height: 50)
                                .foregroundColor(.gray)
                        }
                        VStack(alignment: .leading) {
                            Text(song.name).font(.headline)
                            Text(song.artist + " - " + song.album)
                                .font(.caption).foregroundColor(.gray)
                        }
                    }
                    .onTapGesture {
                        vm.currentSongIndex = vm.songs.firstIndex(where: {$0.id == song.id}) ?? 0
                        vm.loadCurrentSong()
                        vm.playPause()
                    }
                }
                .cornerRadius(25)
            }
            .padding()
        }
    }
}


#Preview {
    MusicPlayerView()
}
