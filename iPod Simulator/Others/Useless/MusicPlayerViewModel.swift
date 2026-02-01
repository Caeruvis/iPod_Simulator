//
//  MusicPlayerViewModel.swift
//  iPod Simulator
//
//  Created by 杨哲仁 on 2025/9/9.
//

/*
import SwiftUI
import AVFoundation

class MusicPlayerViewModel: ObservableObject {
    @Published var currentSong: Song?
    @Published var playlist: [Song] = []
    @Published var isPlaying = false
    @Published var currentTime: TimeInterval = 0
    
    private var player: AVAudioPlayer?
    private var timer: Timer?
    private var playbackModeManager = PlaybackModeManager()
    
    init() {
        AudioSessionManager.shared.setupSession()
    }
    
    func loadSongs(from urls: [URL]) {
        MetadataLoader.loadSongs(from: urls) { songs in
            DispatchQueue.main.async {
                self.playlist = songs
            }
        }
    }
    
    func play(song: Song) {
        do {
            player = try AVAudioPlayer(contentsOf: song.url)
            player?.play()
            isPlaying = true
            currentSong = song
            startTimer()
            NowPlayingInfoManager.shared.updateInfo(for: song)
        } catch {
            print("Error playing song: \(error)")
        }
    }
    
    func playNext() {
        guard let current = currentSong,
              let idx = playlist.firstIndex(of: current) else { return }
        let nextIdx = playbackModeManager.nextIndex(current: idx, total: playlist.count)
        play(song: playlist[nextIdx])
    }
    
    func playPrevious() {
        guard let current = currentSong,
              let idx = playlist.firstIndex(of: current) else { return }
        let prevIdx = playbackModeManager.previousIndex(current: idx, total: playlist.count)
        play(song: playlist[prevIdx])
    }
    
    private func startTimer() {
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { _ in
            self.currentTime = self.player?.currentTime ?? 0
        }
    }
}
*/
