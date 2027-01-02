import Foundation
import AVFoundation
import Combine

@MainActor
final class VoiceMemos: NSObject, ObservableObject, AVAudioPlayerDelegate,
	AVAudioRecorderDelegate
{
	struct Memo: Identifiable, Equatable {
		let url: URL
		let date: Date
		var id: URL { url }
	}

	@Published private(set) var files: [Memo] = []
	@Published private(set) var recording = false
	@Published private(set) var playing: URL?
	@Published private(set) var asking = false
	@Published private(set) var error: String?
	private let folder: URL
	private var recorder: AVAudioRecorder?
	private var playback: AVAudioPlayer?
	private var permissionTask: Task<Void, Never>?
	private let authorize: () async -> Bool
	var elapsed: TimeInterval {
		recorder?.currentTime ?? playback?.currentTime ?? 0
	}

	init(
		folder: URL = URL.documentsDirectory.appending(
			path: "Voice Memos", directoryHint: .isDirectory),
		authorize: @escaping () async -> Bool = {
			await AVAudioApplication.requestRecordPermission()
		}
	)
	{
		self.folder = folder
		self.authorize = authorize
		super.init()
		reload()
	}

	func reload()
	{
		do {
			guard
				FileManager.default.fileExists(
					atPath: folder.path)
			else {
				files = []
				return
			}
			files = try FileManager.default.contentsOfDirectory(
				at: folder,
				includingPropertiesForKeys: [.creationDateKey],
				options: [.skipsHiddenFiles]
			)
			.filter { $0.pathExtension == "m4a" }
			.map {
				Memo(
					url: $0,
					date: (try? $0.resourceValues(forKeys: [
						.creationDateKey
					]).creationDate) ?? .distantPast)
			}
			.sorted { $0.date > $1.date }
		} catch {
			self.error = "无法读取录音列表"
		}
	}

	func record(music: MusicPlayerViewModel)
	{
		guard !asking && !recording else {
			return
		}
		stop()
		error = nil
		asking = true
		permissionTask = Task { [weak self, authorize] in
			let granted = await authorize()
			guard !Task.isCancelled, let self else {
				return
			}
			self.asking = false
			guard granted else {
				self.error = "麦克风未获授权，请在系统设置中允许访问。"
				return
			}
			self.start(music)
		}
	}

	private func start(_ music: MusicPlayerViewModel)
	{
		music.pause()
		let session = AVAudioSession.sharedInstance()
		do {
			try FileManager.default.createDirectory(
				at: folder, withIntermediateDirectories: true)
			try session.setCategory(
				.playAndRecord, mode: .default,
				options: [.defaultToSpeaker])
			try session.setActive(true)
			let url = folder.appending(
				component: UUID().uuidString + ".m4a")
			let recorder = try AVAudioRecorder(
				url: url,
				settings: [
					AVFormatIDKey: kAudioFormatMPEG4AAC,
					AVSampleRateKey: 44_100.0,
					AVNumberOfChannelsKey: 1,
					AVEncoderAudioQualityKey: AVAudioQuality
						.high.rawValue
				])
			recorder.delegate = self
			guard recorder.record() else {
				recorder.deleteRecording()
				throw CocoaError(.fileWriteUnknown)
			}
			self.recorder = recorder
			recording = true
		} catch {
			restoreAudio()
			self.error = "录音无法开始，请检查麦克风和存储空间。"
		}
	}

	func play(_ memo: Memo, music: MusicPlayerViewModel)
	{
		if memo.url == playing {
			stop()
			return
		}
		guard !recording && !asking && files.contains(memo) else {
			return
		}
		stop()
		error = nil
		do {
			let candidate = try AVAudioPlayer(contentsOf: memo.url)
			candidate.delegate = self
			candidate.volume = music.current_volume
			music.pause()
			guard candidate.play() else {
				throw CocoaError(.fileReadCorruptFile)
			}
			playback = candidate
			playing = memo.url
		} catch {
			self.error = "录音无法回放"
		}
	}

	func updateVolume(_ volume: Float)
	{
		playback?.volume = volume
	}

	func stop()
	{
		permissionTask?.cancel()
		permissionTask = nil
		asking = false
		playback?.stop()
		playback = nil
		playing = nil
		if let active = recorder {
			recorder = nil
			active.stop()
			recording = false
			restoreAudio()
			reload()
		}
	}

	func delete(_ memo: Memo)
	{
		guard files.contains(memo), !recording else {
			return
		}
		if playing == memo.url {
			stop()
		}
		do {
			try FileManager.default.removeItem(at: memo.url)
			reload()
		} catch {
			self.error = "录音删除失败"
		}
	}

	private func restoreAudio()
	{
		let session = AVAudioSession.sharedInstance()
		try? session.setActive(
			false, options: .notifyOthersOnDeactivation)
		try? session.setCategory(.playback)
	}

	nonisolated func audioPlayerDidFinishPlaying(
		_ player: AVAudioPlayer, successfully flag: Bool
	)
	{
		let id = ObjectIdentifier(player)
		Task { @MainActor [weak self] in
			guard self?.playback.map(ObjectIdentifier.init) == id
			else {
				return
			}
			self?.stop()
			if !flag {
				self?.error = "回放中断"
			}
		}
	}

	nonisolated func audioPlayerDecodeErrorDidOccur(
		_ player: AVAudioPlayer, error: Error?
	)
	{
		audioPlayerDidFinishPlaying(player, successfully: false)
	}

	nonisolated func audioRecorderEncodeErrorDidOccur(
		_ recorder: AVAudioRecorder, error: Error?
	)
	{
		audioRecorderDidFinishRecording(recorder, successfully: false)
	}

	nonisolated func audioRecorderDidFinishRecording(
		_ recorder: AVAudioRecorder, successfully flag: Bool
	)
	{
		let id = ObjectIdentifier(recorder)
		Task { @MainActor [weak self] in
			guard self?.recorder.map(ObjectIdentifier.init) == id
			else {
				return
			}
			self?.stop()
			if !flag {
				self?.error = "录音中断"
			}
		}
	}
}
