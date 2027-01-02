import AVFoundation

/// Locates and names batch outputs without touching the conversion or UI state.
enum AudioConversionFiles {
	static func flac_files(in directory: URL) throws -> [URL]
	{
		try FileManager.default.contentsOfDirectory(
			atPath: directory.path
		)
		.filter { $0.lowercased().hasSuffix(".flac") }
		.map { directory.appendingPathComponent($0) }
	}

	static func output_url(for input: URL) -> URL
	{
		FileManager.default.temporaryDirectory
			.appendingPathComponent(input.lastPathComponent)
			.deletingPathExtension()
			.appendingPathExtension("m4a")
	}
}

/// AVFoundation calls the writer on this actor's serial dispatch queue.
/// Reading, writing and completion all share the same isolation domain.
private actor AudioConversion {
	private struct Context {
		let reader: AVAssetReader
		let writer: AVAssetWriter
		let output: AVAssetReaderTrackOutput
		let input: AVAssetWriterInput
	}

	private let input_url: URL
	private let output_url: URL
	private nonisolated let queue = DispatchSerialQueue(
		label: "audioConversionQueue")
	nonisolated var unownedExecutor: UnownedSerialExecutor {
		queue.asUnownedSerialExecutor()
	}
	private var completion: (@Sendable (Bool) -> Void)?
	private var context: Context?
	private var is_finishing = false
	private var is_finished = false

	init(
		input_url: URL, output_url: URL,
		completion: @escaping @Sendable (Bool) -> Void
	)
	{
		self.input_url = input_url
		self.output_url = output_url
		self.completion = completion
	}

	func start() async
	{
		let asset = AVURLAsset(url: input_url)
		do {
			guard
				let track = try await asset.loadTracks(
					withMediaType: .audio
				).first
			else {
				throw ConversionError.no_audio_track
			}
			prepare_conversion(asset: asset, track: track)
		} catch {
			complete(false)
		}
	}

	private func prepare_conversion(asset: AVURLAsset, track: AVAssetTrack)
	{
		do {
			let context = try make_context(
				asset: asset, track: track)
			self.context = context
			guard context.reader.startReading(),
				context.writer.startWriting()
			else {
				complete(false)
				return
			}
			context.writer.startSession(atSourceTime: .zero)
			context.input.requestMediaDataWhenReady(on: queue) {
				self.assumeIsolated { $0.transfer_samples() }
			}
		} catch {
			complete(false)
		}
	}

	private func make_context(asset: AVURLAsset, track: AVAssetTrack) throws
		-> Context
	{
		let reader = try AVAssetReader(asset: asset)
		let writer = try AVAssetWriter(
			outputURL: output_url, fileType: .m4a)
		let output = AVAssetReaderTrackOutput(
			track: track,
			outputSettings: [AVFormatIDKey: kAudioFormatLinearPCM]
		)
		let input = AVAssetWriterInput(
			mediaType: .audio,
			outputSettings: [
				AVFormatIDKey: kAudioFormatAppleLossless,
				AVSampleRateKey: 44100,
				AVNumberOfChannelsKey: 2,
				AVEncoderBitDepthHintKey:
					try source_bit_depth()
			])
		guard reader.canAdd(output), writer.canAdd(input) else {
			throw ConversionError.unsupported_format
		}
		reader.add(output)
		writer.add(input)
		input.expectsMediaDataInRealTime = false
		return Context(
			reader: reader, writer: writer, output: output,
			input: input)
	}

	private func source_bit_depth() throws -> Int
	{
		let format = try AVAudioFile(forReading: input_url).fileFormat
		let bits = Int(format.streamDescription.pointee.mBitsPerChannel)
		return [16, 20, 24, 32].contains(bits) ? bits : 24
	}

	private func transfer_samples()
	{
		guard !is_finishing, !is_finished, let context else {
			return
		}
		while context.input.isReadyForMoreMediaData {
			guard let buffer = context.output.copyNextSampleBuffer()
			else {
				finish_writing(context)
				return
			}
			guard context.input.append(buffer) else {
				complete(false)
				return
			}
		}
	}

	private func finish_writing(_ context: Context)
	{
		is_finishing = true
		guard context.reader.status == .completed else {
			complete(false)
			return
		}
		context.input.markAsFinished()
		context.writer.finishWriting {
			Task { await self.writerFinished() }
		}
	}

	private func writerFinished()
	{
		complete(context?.writer.status == .completed)
	}

	private func complete(_ succeeded: Bool)
	{
		guard !is_finished else {
			return
		}
		is_finished = true
		if !succeeded {
			context?.reader.cancelReading()
			context?.writer.cancelWriting()
		}
		let callback = completion
		completion = nil
		context = nil
		callback?(succeeded)
	}

	private enum ConversionError: Error {
		case no_audio_track
		case unsupported_format
	}
}

/// Converts decoded audio to the existing 44.1 kHz, stereo ALAC output format.
func convert_flac_to_apple_lossless(
	input_url: URL, output_url: URL,
	completion: @escaping @Sendable (Bool) -> Void
)
{
	let conversion = AudioConversion(
		input_url: input_url, output_url: output_url,
		completion: completion
	)
	Task { await conversion.start() }
}

func convert_file(_ input_url: URL) async -> Bool
{
	await withCheckedContinuation { continuation in
		convert_flac_to_apple_lossless(
			input_url: input_url,
			output_url: AudioConversionFiles.output_url(
				for: input_url)
		) { succeeded in
			continuation.resume(returning: succeeded)
		}
	}
}
