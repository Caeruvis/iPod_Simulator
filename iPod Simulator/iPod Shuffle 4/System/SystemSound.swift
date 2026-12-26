import AVFoundation

/// This player is reserved for short device sounds. It never owns the music queue.
@MainActor
final class SoundPlayer: NSObject, AVAudioPlayerDelegate {
	private(set) var player: AVAudioPlayer?
	private var completion: (() -> Void)?

	func play(_ name: String, completion: @escaping () -> Void)
	{
		stop()
		guard
			let url = Bundle.main.url(
				forResource: name, withExtension: "wav"),
			let sound = try? AVAudioPlayer(contentsOf: url)
		else {
			completion()
			return
		}
		player = sound
		self.completion = completion
		sound.delegate = self
		sound.volume = 0.55
		if !sound.play() {
			finish(ObjectIdentifier(sound))
		}
	}

	func stop()
	{
		completion = nil
		player?.stop()
		player = nil
	}

	private func finish(_ id: ObjectIdentifier)
	{
		guard player.map(ObjectIdentifier.init) == id else {
			return
		}
		let callback = completion
		stop()
		callback?()
	}

	nonisolated func audioPlayerDidFinishPlaying(
		_ player: AVAudioPlayer, successfully flag: Bool
	)
	{
		let id = ObjectIdentifier(player)
		Task { @MainActor [weak self] in self?.finish(id) }
	}

	nonisolated func audioPlayerDecodeErrorDidOccur(
		_ player: AVAudioPlayer, error: Error?
	)
	{
		let id = ObjectIdentifier(player)
		Task { @MainActor [weak self] in self?.finish(id) }
	}
}
