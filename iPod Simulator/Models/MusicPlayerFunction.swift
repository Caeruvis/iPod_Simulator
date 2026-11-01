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
	case repeat_all, repeat_one, shuffle

	var icon_name: String {
		switch self {
		case .repeat_all:
			return "repeat"
		case .repeat_one:
			return "repeat.1"
		case .shuffle:
			return "shuffle"
		}
	}

	mutating func toggle()
	{
		let all_cases = Self.allCases
		if let current_index = all_cases.firstIndex(of: self) {
			self = all_cases[(current_index + 1) % all_cases.count]
		}
	}
}

// MARK: - Song Model

struct Song: Identifiable {
	let id = UUID()
	let name: String
	let artist: String
	let file_name: String
	let duration: TimeInterval
	var artwork: UIImage?
	var album: String = ""

	// MARK: Load Single Song Metadata
	static func load(from file_name: String) async -> Song?
	{
		guard
			let url = Bundle.main.url(
				forResource: file_name, withExtension: nil)
		else {
			return nil
		}
		let asset = AVAsset(url: url)

		var title = file_name
		var artist = "Unknown"
		let duration = asset.duration.seconds
		var artwork: UIImage? = nil
		var album: String = ""

		do {
			let metadata = try await asset.load(.commonMetadata)
			for item in metadata {
				if item.commonKey?.rawValue == "title",
					let value = item.value as? String {
					title = value
				} else if item.commonKey?.rawValue == "artist",
					let value = item.value as? String {
					artist = value
				} else if item.commonKey?.rawValue
					== "albumName",
					let value = item.value as? String {
					album = value
				} else if item.commonKey?.rawValue == "artwork",
					let data = item.dataValue,
					let image = UIImage(data: data) {
					artwork = image
				}
			}
		} catch {
			print("\u{274C} Metadata loading failed: \(error)")
		}

		return Song(
			name: title, artist: artist, file_name: file_name,
			duration: duration, artwork: artwork,
			album: album)
	}

	// MARK: Load All Songs in Bundle
	static func load_all_songs() async -> [Song]
	{
		var result: [Song] = []
		let supported_extensions = [
			"mp3", "m4a", "aiff", "aac", "movpkg"
		]

		if let path = Bundle.main.resourcePath {
			let files = try? FileManager.default
				.contentsOfDirectory(atPath: path)
			let audio_files =
				files?.filter {
					supported_extensions.contains(
						URL(fileURLWithPath: $0)
							.pathExtension
							.lowercased())
				} ?? []

			for file in audio_files {
				if let song = await Song.load(from: file) {
					result.append(song)
				}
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
	let song_indices: [Int]
}

// MARK: - Music Player ViewModel

class MusicPlayerViewModel: NSObject, ObservableObject, AVAudioPlayerDelegate {

	// MARK: - Environment & State
	@EnvironmentObject var menu_stack: MenuCase
	@EnvironmentObject var serial: Index
	@StateObject var menu_case = MenuCase()
	@Published var songs: [Song] = [] {
		didSet {
			shuffle_queue.removeAll()
			generate_albums()
			generate_artists_list()
			if songs.isEmpty {
				reset_playback()
			}
		}
	}
	@Published var current_song_index = 0
	@Published var is_playing = false
	@Published var current_time: TimeInterval = 0
	@Published var duration: TimeInterval = 1
	@Published var playback_mode: PlaybackMode = .repeat_all
	@Published var show_playlist = false
	@Published var current_index: Int = 0
	@Published var is_ducked = false
	@Published var current_volume: Float = 1.0
	@Published var is_speech_active = false
	@Published var artists: [String] = []
	@Published private(set) var albums: [AlbumGroup] = []
	var is_ducked_by_speech: Bool = false

	// MARK: - Player & Timer
	var player: AVAudioPlayer?
	var timer: Timer?
	private var shuffle_queue: [Int] = []

	// MARK: - Initialization
	override convenience init()
	{
		self.init(load_library: true)
	}

	init(load_library: Bool)
	{
		super.init()
		if load_library {
			configure_audio_session()
			load_songs()
		}
	}

	// MARK: - Volume Control
	func duck_music_volume(by_speech: Bool = false)
	{
		guard let player = player, !is_ducked else {
			return
		}
		current_volume = player.volume
		player.setVolume(0.1, fadeDuration: 0.4)
		is_ducked = true
		is_ducked_by_speech = by_speech
	}

	func restore_music_volume()
	{
		guard let player = player, is_ducked else {
			return
		}
		player.setVolume(current_volume, fadeDuration: 0.4)
		is_ducked = false
		is_ducked_by_speech = false
	}

	// MARK: - Audio Session
	private func configure_audio_session()
	{
		do {
			try AVAudioSession.sharedInstance().setCategory(
				.playback, mode: .default)
			try AVAudioSession.sharedInstance().setActive(true)
		} catch {
			print("音频会话配置失败: \(error)")
		}
	}

	// MARK: - Remote Command Center
	private func setup_remote_command_center()
	{
		let command_center = MPRemoteCommandCenter.shared()
		command_center.playCommand.addTarget { [weak self] _ in
			guard let self, self.current_song != nil,
				let player = self.player
			else {
				return .commandFailed
			}
			player.play()
			self.is_playing = true
			self.start_timer()
			self.update_now_playing_info()
			return .success
		}
		command_center.pauseCommand.addTarget { [weak self] _ in
			self?.player?.pause()
			self?.is_playing = false
			self?.stop_timer()
			self?.update_now_playing_info()
			return .success
		}
		command_center.nextTrackCommand.addTarget { [weak self] _ in
			self?.next_song()
			return .success
		}
		command_center.previousTrackCommand.addTarget { [weak self] _ in
			self?.previous_song()
			return .success
		}
		command_center.changePlaybackPositionCommand.addTarget {
			[weak self] event in
			guard
				let event = event
					as? MPChangePlaybackPositionCommandEvent
			else {
				return .commandFailed
			}
			self?.seek(to: event.positionTime)
			self?.update_now_playing_info()
			return .success
		}
	}

	// MARK: - Songs Loading
	func load_songs()
	{
		configure_audio_session()
		Task {
			let loaded = await Song.load_all_songs()
			await MainActor.run {
				self.songs = loaded
				self.load_current_song()
			}
		}
	}

	func generate_artists_list()
	{
		let all_artists = songs.map { $0.artist }
		let unique_artists = Set(all_artists)
		artists = Array(unique_artists).sorted()
	}

	private func generate_albums()
	{
		albums = AlbumGrouping.make_albums(from: songs)
	}

	// MARK: - Current Song
	var current_song: Song? {
		guard songs.indices.contains(current_song_index) else {
			return nil
		}
		return songs[current_song_index]
	}

	@discardableResult
	private func prepare_song_selection() -> Bool
	{
		guard !songs.isEmpty else {
			reset_playback()
			return false
		}
		if !songs.indices.contains(current_song_index) {
			current_song_index = 0
			current_index = 0
		}
		return true
	}

	private func reset_playback()
	{
		timer?.invalidate()
		timer = nil
		player?.stop()
		player = nil
		current_song_index = 0
		current_index = 0
		current_time = 0
		duration = 1
		is_playing = false
		is_ducked = false
		is_ducked_by_speech = false
		shuffle_queue.removeAll()
		MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
	}

	func load_current_song()
	{
		stop_timer()
		guard prepare_song_selection(), let song = current_song else {
			return
		}
		guard
			let url = Bundle.main.url(
				forResource: song.file_name, withExtension: nil)
		else {
			return
		}

		do {
			player = try AVAudioPlayer(contentsOf: url)
			player?.delegate = self
			duration = player?.duration ?? 1
			current_time = 0
			player?.prepareToPlay()

			DispatchQueue.main.async {
				if self.is_ducked && !self.is_ducked_by_speech {
					self.player?.volume = 0.2
				} else {
					self.player?.volume =
						self.current_volume
				}
			}
		} catch {
			print("\u{274C} Audio load failed: \(error)")
		}
	}

	// MARK: - Playback Controls
	func play_song(at index: Int)
	{
		guard songs.indices.contains(index) else {
			return
		}
		current_song_index = index
		current_index = index
		load_current_song()
		play_from_beginning()
	}

	func play_pause()
	{
		guard prepare_song_selection() else {
			return
		}
		guard let player = player else {
			return
		}
		if player.isPlaying {
			player.pause()
			stop_timer()
		} else {
			try? AVAudioSession.sharedInstance().setActive(true)
			UIApplication.shared.beginReceivingRemoteControlEvents()
			player.play()
			start_timer()
		}
		is_playing = player.isPlaying
		update_now_playing_info()
	}

	func play_from_beginning()
	{
		guard prepare_song_selection() else {
			return
		}
		update_now_playing_info()
		player?.currentTime = 0
		current_time = 0
		player?.play()
		is_playing = true
		start_timer()
	}

	func next_song()
	{
		guard prepare_song_selection() else {
			return
		}
		update_now_playing_info()
		switch playback_mode {
		case .repeat_all:
			current_song_index =
				(current_song_index + 1) % songs.count
		case .repeat_one:
			break
		case .shuffle:
			if shuffle_queue.isEmpty {
				shuffle_queue = Array(0 ..< songs.count)
					.shuffled()
			}
			current_song_index = shuffle_queue.removeFirst()
		}
		load_current_song()
		if is_playing {
			play_from_beginning()
		}
		if is_speech_active {
			duck_music_volume(by_speech: true)
		} else if is_ducked {
			restore_music_volume()
		}
	}

	func previous_song()
	{
		guard prepare_song_selection() else {
			return
		}
		update_now_playing_info()
		guard let player = player else {
			return
		}
		if player.currentTime > 10 {
			player.currentTime = 0
			current_time = 0
		} else {
			current_song_index =
				(current_song_index - 1 + songs.count)
				% songs.count
			load_current_song()
			if is_playing {
				play_from_beginning()
			}
		}
		if is_speech_active {
			duck_music_volume(by_speech: true)
		} else if is_ducked {
			restore_music_volume()
		}
	}

	func seek(to time: TimeInterval)
	{
		guard prepare_song_selection() else {
			return
		}
		update_now_playing_info()
		player?.currentTime = time
		current_time = time
	}

	// MARK: - Timer
	private func start_timer()
	{
		guard prepare_song_selection(), player != nil else {
			return
		}
		update_now_playing_info()
		stop_timer()
		timer = Timer.scheduledTimer(
			withTimeInterval: 0.5, repeats: true
		) { _ in
			self.current_time = self.player?.currentTime ?? 0
		}
	}

	private func stop_timer()
	{
		update_now_playing_info()
		timer?.invalidate()
		timer = nil
	}

	// MARK: - AVAudioPlayer Delegate
	func audioPlayerDidFinishPlaying(
		_ player: AVAudioPlayer, successfully flag: Bool
	)
	{
		update_now_playing_info()
		DispatchQueue.main.async {
			if self.playback_mode == .repeat_one {
				self.load_current_song()
				self.play_from_beginning()
			} else {
				self.next_song()
			}
		}
	}

	// MARK: - Now Playing Info
	private func update_now_playing_info()
	{
		guard let song = current_song else {
			MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
			return
		}
		var now_playing_info: [String: Any] = [
			MPMediaItemPropertyTitle: song.name,
			MPMediaItemPropertyArtist: song.artist,
			MPMediaItemPropertyAlbumTitle: song.album,
			MPNowPlayingInfoPropertyElapsedPlaybackTime:
				current_time,
			MPMediaItemPropertyPlaybackDuration: duration,
			MPNowPlayingInfoPropertyPlaybackRate: is_playing
				? 1.0 : 0.0
		]

		if let artwork_image = song.artwork {
			let artwork = MPMediaItemArtwork(
				boundsSize: artwork_image.size
			) { _ in artwork_image }
			now_playing_info[MPMediaItemPropertyArtwork] = artwork
		}

		MPNowPlayingInfoCenter.default().nowPlayingInfo =
			now_playing_info
	}

	// MARK: - Fade Out
	func fade_out_and_stop(duration: TimeInterval = 0.5)
	{
		guard prepare_song_selection() else {
			return
		}
		guard let player = player else {
			return
		}

		let steps = 20
		let interval = duration / Double(steps)
		let initial_volume = player.volume
		var current_step = 0

		Timer.scheduledTimer(withTimeInterval: interval, repeats: true)
		{ timer in
			current_step += 1
			let new_volume =
				initial_volume * Float(steps - current_step)
				/ Float(steps)
			player.volume = max(new_volume, 0)

			if current_step >= steps {
				timer.invalidate()
				player.pause()
				player.volume = initial_volume
				self.is_playing = false
			}
		}
	}
}
