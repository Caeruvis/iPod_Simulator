//
//  MusicPlayerFunction.swift
//  iPod Simulator
//
//  Created by 杨哲仁 on 2025/7/6.
//

import SwiftUI
import AVFoundation
import MediaPlayer
import MusicKit
import Foundation
import UIKit

// MARK: - Playback Mode

enum PlaybackMode: CaseIterable {
    case repeatAll, repeatOne, shuffle

    var iconName: String {
        switch self {
        case .repeatAll: return "repeat"
        case .repeatOne: return "repeat.1"
        case .shuffle: return "shuffle"
        }
    }

    mutating func toggle() {
        let allCases = Self.allCases
        if let currentIndex = allCases.firstIndex(of: self) {
            self = allCases[(currentIndex + 1) % allCases.count]
        }
    }
}

// MARK: - Song Model

struct Song: Identifiable {
    let id = UUID()
    let name: String
    let artist: String
    let fileName: String
    let duration: TimeInterval
    var artwork: UIImage?
    var album: String = ""

    // MARK: Load Single Song Metadata
    static func load(from fileName: String) async -> Song {
        let url = Bundle.main.url(forResource: fileName, withExtension: nil)!
        let asset = AVAsset(url: url)

        var title = fileName
        var artist = "Unknown"
        let duration = asset.duration.seconds
        var artwork: UIImage? = nil
        var album: String = ""

        do {
            let metadata = try await asset.load(.commonMetadata)
            for item in metadata {
                if item.commonKey?.rawValue == "title", let value = item.value as? String {
                    title = value
                } else if item.commonKey?.rawValue == "artist", let value = item.value as? String {
                    artist = value
                } else if item.commonKey?.rawValue == "albumName", let value = item.value as? String {
                    album = value
                } else if item.commonKey?.rawValue == "artwork", let data = item.dataValue, let image = UIImage(data: data) {
                    artwork = image
                }
            }
        } catch {
            print("\u{274C} Metadata loading failed: \(error)")
        }

        return Song(name: title, artist: artist, fileName: fileName, duration: duration, artwork: artwork, album: album)
    }

    // MARK: Load All Songs in Bundle
    static func loadAllSongs() async -> [Song] {
        var result: [Song] = []
        let supportedExtensions = ["mp3", "m4a", "aiff", "aac", "movpkg"]

        if let path = Bundle.main.resourcePath {
            let files = try? FileManager.default.contentsOfDirectory(atPath: path)
            let audioFiles = files?.filter {
                supportedExtensions.contains(URL(fileURLWithPath: $0).pathExtension.lowercased())
            } ?? []

            for file in audioFiles {
                let song = await Song.load(from: file)
                result.append(song)
            }
        }
        return result
    }
}

// MARK: - Album Model

struct AlbumGroup: Identifiable {
    let id = UUID()
    let name: String
    let artist: String
    let artwork: UIImage?
    let songIndices: [Int]
}

private struct AlbumGroupKey: Hashable {
    let name: String
    let artworkData: Data?
}

// MARK: - Music Player ViewModel

class MusicPlayerViewModel: NSObject, ObservableObject, AVAudioPlayerDelegate {

    // MARK: - Environment & State
    @EnvironmentObject var menuStack: MenuCase
    @EnvironmentObject var serial: Index
    @StateObject var menuCase = MenuCase()
    @Published var songs: [Song] = []
    @Published var currentSongIndex = 0
    @Published var isPlaying = false
    @Published var currentTime: TimeInterval = 0
    @Published var duration: TimeInterval = 1
    @Published var playbackMode: PlaybackMode = .repeatAll
    @Published var showPlaylist = false
    @Published var currentIndex: Int = 0
    @Published var isDucked = false
    @Published var currentVolume: Float = 1.0
    @Published var isSpeechActive = false
    @Published var composers: [String] = []
    @Published private(set) var albums: [AlbumGroup] = []
    var isDuckedBySpeech: Bool = false

    // MARK: - Player & Timer
    var player: AVAudioPlayer?
    var timer: Timer?
    private var shuffleQueue: [Int] = []

    // MARK: - Initialization
    override init() {
        super.init()
        configureAudioSession()
        loadSongs()
    }

    // MARK: - Volume Control
    func duckMusicVolume(bySpeech: Bool = false) {
        guard let player = player, !isDucked else { return }
        currentVolume = player.volume
        player.setVolume(0.1, fadeDuration: 0.4)
        isDucked = true
        isDuckedBySpeech = bySpeech
    }

    func restoreMusicVolume() {
        guard let player = player, isDucked else { return }
        player.setVolume(currentVolume, fadeDuration: 0.4)
        isDucked = false
        isDuckedBySpeech = false
    }

    // MARK: - Audio Session
    private func configureAudioSession() {
        do {
            try AVAudioSession.sharedInstance().setCategory(.playback, mode: .default)
            try AVAudioSession.sharedInstance().setActive(true)
        } catch {
            print("音频会话配置失败: \(error)")
        }
    }

    // MARK: - Remote Command Center
    private func setupRemoteCommandCenter() {
        let commandCenter = MPRemoteCommandCenter.shared()
        commandCenter.playCommand.addTarget { [weak self] _ in
            self?.player?.play()
            self?.isPlaying = true
            self?.startTimer()
            self?.updateNowPlayingInfo()
            return .success
        }
        commandCenter.pauseCommand.addTarget { [weak self] _ in
            self?.player?.pause()
            self?.isPlaying = false
            self?.stopTimer()
            self?.updateNowPlayingInfo()
            return .success
        }
        commandCenter.nextTrackCommand.addTarget { [weak self] _ in
            self?.nextSong()
            return .success
        }
        commandCenter.previousTrackCommand.addTarget { [weak self] _ in
            self?.previousSong()
            return .success
        }
        commandCenter.changePlaybackPositionCommand.addTarget { [weak self] event in
            guard let event = event as? MPChangePlaybackPositionCommandEvent else { return .commandFailed }
            self?.seek(to: event.positionTime)
            self?.updateNowPlayingInfo()
            return .success
        }
    }

    // MARK: - Songs Loading
    func loadSongs() {
        configureAudioSession()
        Task {
            let loaded = await Song.loadAllSongs()
            await MainActor.run {
                self.songs = loaded
                self.generateAlbums()
                self.loadCurrentSong()
                self.generateComposersList()
            }
        }
    }

    func generateComposersList() {
        let allArtists = songs.map { $0.artist }
        let uniqueArtists = Set(allArtists)
        composers = Array(uniqueArtists).sorted()
    }

    private func generateAlbums() {
        var albumIndicesByKey: [AlbumGroupKey: Int] = [:]
        var albumNames: [String] = []
        var albumArtworks: [UIImage?] = []
        var groupedSongIndices: [[Int]] = []

        for (songIndex, song) in songs.enumerated() {
            let trimmedName = song.album.trimmingCharacters(in: .whitespacesAndNewlines)
            let albumName = trimmedName.isEmpty ? "未知专辑" : trimmedName
            let key = AlbumGroupKey(name: albumName, artworkData: song.artwork?.pngData())

            if let albumIndex = albumIndicesByKey[key] {
                groupedSongIndices[albumIndex].append(songIndex)
            } else {
                albumIndicesByKey[key] = groupedSongIndices.count
                albumNames.append(albumName)
                albumArtworks.append(song.artwork)
                groupedSongIndices.append([songIndex])
            }
        }

        albums = groupedSongIndices.indices.map { index in
            let artists = groupedSongIndices[index].reduce(into: [String]()) { result, songIndex in
                let artist = songs[songIndex].artist
                if !result.contains(artist) {
                    result.append(artist)
                }
            }

            return AlbumGroup(
                name: albumNames[index],
                artist: artists.count == 1 ? artists[0] : "多位艺术家",
                artwork: albumArtworks[index],
                songIndices: groupedSongIndices[index]
            )
        }.sorted { lhs, rhs in
            let artistOrder = lhs.artist.localizedCaseInsensitiveCompare(rhs.artist)
            if artistOrder == .orderedSame {
                return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
            }
            return artistOrder == .orderedAscending
        }
    }

    // MARK: - Current Song
    var currentSong: Song {
        songs[currentSongIndex]
    }

    func loadCurrentSong() {
        stopTimer()
        let song = songs[currentSongIndex]
        guard let url = Bundle.main.url(forResource: song.fileName, withExtension: nil) else { return }

        do {
            player = try AVAudioPlayer(contentsOf: url)
            player?.delegate = self
            duration = player?.duration ?? 1
            currentTime = 0
            player?.prepareToPlay()

            DispatchQueue.main.async {
                if self.isDucked && !self.isDuckedBySpeech {
                    self.player?.volume = 0.2
                } else {
                    self.player?.volume = self.currentVolume
                }
            }
        } catch {
            print("\u{274C} Audio load failed: \(error)")
        }
    }

    // MARK: - Playback Controls
    func playSong(at index: Int) {
        guard songs.indices.contains(index) else { return }
        currentSongIndex = index
        currentIndex = index
        loadCurrentSong()
        playFromBeginning()
    }

    func playPause() {
        guard let player = player else { return }
        if player.isPlaying {
            player.pause()
            stopTimer()
        } else {
            try? AVAudioSession.sharedInstance().setActive(true)
            UIApplication.shared.beginReceivingRemoteControlEvents()
            player.play()
            startTimer()
        }
        isPlaying = player.isPlaying
        updateNowPlayingInfo()
    }

    func playFromBeginning() {
        updateNowPlayingInfo()
        player?.currentTime = 0
        currentTime = 0
        player?.play()
        isPlaying = true
        startTimer()
    }

    func nextSong() {
        updateNowPlayingInfo()
        switch playbackMode {
        case .repeatAll:
            currentSongIndex = (currentSongIndex + 1) % songs.count
        case .repeatOne:
            break
        case .shuffle:
            if shuffleQueue.isEmpty {
                shuffleQueue = Array(0..<songs.count).shuffled()
            }
            currentSongIndex = shuffleQueue.removeFirst()
        }
        loadCurrentSong()
        if isPlaying { playFromBeginning() }
        if isSpeechActive {
            duckMusicVolume(bySpeech: true)
        } else if isDucked {
            restoreMusicVolume()
        }
    }

    func previousSong() {
        updateNowPlayingInfo()
        guard let player = player else { return }
        if player.currentTime > 10 {
            player.currentTime = 0
            currentTime = 0
        } else {
            currentSongIndex = (currentSongIndex - 1 + songs.count) % songs.count
            loadCurrentSong()
            if isPlaying { playFromBeginning() }
        }
        if isSpeechActive {
            duckMusicVolume(bySpeech: true)
        } else if isDucked {
            restoreMusicVolume()
        }
    }

    func seek(to time: TimeInterval) {
        updateNowPlayingInfo()
        player?.currentTime = time
        currentTime = time
    }

    // MARK: - Timer
    private func startTimer() {
        updateNowPlayingInfo()
        stopTimer()
        timer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { _ in
            self.currentTime = self.player?.currentTime ?? 0
        }
    }

    private func stopTimer() {
        updateNowPlayingInfo()
        timer?.invalidate()
        timer = nil
    }

    // MARK: - AVAudioPlayer Delegate
    func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        updateNowPlayingInfo()
        DispatchQueue.main.async {
            if self.playbackMode == .repeatOne {
                self.loadCurrentSong()
                self.playFromBeginning()
            } else {
                self.nextSong()
            }
        }
    }

    // MARK: - Now Playing Info
    private func updateNowPlayingInfo() {
        var nowPlayingInfo: [String: Any] = [
            MPMediaItemPropertyTitle: currentSong.name,
            MPMediaItemPropertyArtist: currentSong.artist,
            MPMediaItemPropertyAlbumTitle: currentSong.album,
            MPNowPlayingInfoPropertyElapsedPlaybackTime: currentTime,
            MPMediaItemPropertyPlaybackDuration: duration,
            MPNowPlayingInfoPropertyPlaybackRate: isPlaying ? 1.0 : 0.0
        ]

        if let artworkImage = currentSong.artwork {
            let artwork = MPMediaItemArtwork(boundsSize: artworkImage.size) { _ in artworkImage }
            nowPlayingInfo[MPMediaItemPropertyArtwork] = artwork
        }

        MPNowPlayingInfoCenter.default().nowPlayingInfo = nowPlayingInfo
    }

    // MARK: - Fade Out
    func fadeOutAndStop(duration: TimeInterval = 0.5) {
        guard let player = player else { return }

        let steps = 20
        let interval = duration / Double(steps)
        let initialVolume = player.volume
        var currentStep = 0

        Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { timer in
            currentStep += 1
            let newVolume = initialVolume * Float(steps - currentStep) / Float(steps)
            player.volume = max(newVolume, 0)

            if currentStep >= steps {
                timer.invalidate()
                player.pause()
                player.volume = initialVolume
                self.isPlaying = false
            }
        }
    }
}
