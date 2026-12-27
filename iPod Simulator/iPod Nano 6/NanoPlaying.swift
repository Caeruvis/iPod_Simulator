import SwiftUI
import MusicKit

struct NanoPlaying: View {
	@EnvironmentObject private var vm: MusicPlayerViewModel
	@EnvironmentObject private var nano: NanoState
	@Environment(\.accessibilityReduceMotion) private var reduceMotion
	@Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
	@Environment(\.nanoActive) private var active
	@Environment(\.nanoDrag) private var drag
	@State private var lastTouch = 0

	var body: some View {
		if let song = vm.current_song {
			let count = song.lyrics.isEmpty ? 2 : 3
			ZStack {
				NanoCover(song: song).id(song.id)
				if nano.showControls {
					Color.black.opacity(0.66)
						.allowsHitTesting(false)
					NanoPanels(
						count: count,
						selection: min(
							nano.controls, count - 1
						)
					) { index in
						panel(index, song: song)
					}
					if nano.controls != 2 {
						metadata(song).allowsHitTesting(
							false)
					}
					NanoDots(
						count: count,
						selected: nano.controls
					)
					.position(x: 144, y: 272)
					.allowsHitTesting(false)
				} else {
					backgroundTap
				}
				if vm.preparing {
					ProgressView().tint(.white)
						.frame(width: 62, height: 62)
						.background(
							.black.opacity(0.76),
							in: RoundedRectangle(
								cornerRadius: 9)
						)
				}
				if let error = vm.playbackError {
					Text(error).lineLimit(2).font(.footnote)
						.padding(6).background(
							.black.opacity(0.85)
						)
						.frame(
							maxHeight: .infinity,
							alignment: .top)
				}
			}
			.animation(
				reduceMotion ? nil : .easeInOut(duration: 0.17),
				value: nano.showControls
			)
			.onChange(of: vm.playbackEntry) {
				if nano.controls >= count {
					nano.controls = 0
				}
				lastTouch += 1
			}
			.onChange(of: vm.is_playing) { _, playing in
				if !playing {
					nano.showControls = true
				}
			}
			.task(
				id: HideKey(
					automatic: shouldHide, touch: lastTouch)
			) {
				guard shouldHide else {
					return
				}
				do {
					try await Task.sleep(for: .seconds(5))
					if !Task.isCancelled && shouldHide {
						nano.showControls = false
					}
				} catch {}
			}
			.accessibilityElement(children: .contain)
			.accessibilityIdentifier("nano.playing")
		} else {
			NanoEmpty()
		}
	}

	private struct HideKey: Equatable {
		let automatic: Bool
		let touch: Int
	}

	private var shouldHide: Bool {
		active && !voiceOver && vm.is_playing && nano.showControls
			&& nano.controls == 0
			&& drag == 0 && !vm.preparing && vm.playbackError == nil
	}

	private var backgroundTap: some View {
		Color.clear.contentShape(Rectangle())
			.onTapGesture { nano.showControls.toggle() }
			.nanoHomeHold()
			.accessibilityElement(children: .ignore)
			.accessibilityLabel(
				nano.showControls ? "隐藏播放控制" : "显示播放控制"
			)
			.accessibilityIdentifier("nano.cover")
	}

	private func metadata(_ song: Song) -> some View
	{
		VStack(spacing: 0) {
			Text(song.artist)
			Text(song.name).bold().accessibilityIdentifier(
				"nano.track.title")
			Text(song.album)
		}
		.font(.system(size: 20))
		.lineLimit(1)
		.shadow(color: .black, radius: 1.4, y: 1)
		.padding(.horizontal, 7).padding(.top, 5)
		.frame(maxHeight: .infinity, alignment: .top)
	}

	@ViewBuilder private func panel(_ index: Int, song: Song) -> some View
	{
		ZStack {
			backgroundTap
			if index == 2 {
				ScrollView {
					Text(
						song.lyrics.joined(
							separator: "\n")
					)
					.font(
						.system(
							size: 20,
							weight: .medium)
					)
					.lineSpacing(5).shadow(radius: 1)
					.padding(.horizontal, 12)
					.frame(
						maxWidth: .infinity,
						alignment: .leading)
				}
				.padding(.top, 10).padding(.bottom, 28)
				.accessibilityIdentifier("nano.lyrics")
			} else if index == 0 {
				transport
				if song.allowsResume {
					NanoScrubber().position(x: 144, y: 231)
				}
				Button {
					nano.open(.trackInfo)
				} label: {
					Image(systemName: "info.circle.fill")
						.font(.system(size: 25))
						.frame(width: 46, height: 46)
						.contentShape(Rectangle())
				}
				.opacity(0.78).position(x: 265, y: 265)
				.accessibilityLabel("评分和专辑曲目")
				.accessibilityIdentifier("nano.info")
			} else {
				let count = vm.queue.group.indices.count
				if count > 0 {
					Text(
						"\(vm.queue.cursor + 1) / \(count)"
					)
					.font(.system(size: 17)).shadow(
						radius: 1
					)
					.position(x: 144, y: 98)
					.accessibilityIdentifier(
						"nano.position")
				}
				modes(spoken: song.allowsResume)
				NanoScrubber().position(x: 144, y: 231)
			}
		}.buttonStyle(NanoPanelButton())
	}

	private var transport: some View {
		let middle = vm.is_playing ? "pause.fill" : "play.fill"
		return HStack(spacing: 0) {
			NanoSkip(forward: false, lastTouch: $lastTouch)
			Button {
				lastTouch += 1
				vm.play_pause()
			} label: {
				NanoMetalIcon(name: middle, size: 46)
					.frame(width: 96, height: 88)
					.contentShape(Rectangle())
			}
			.accessibilityLabel(vm.is_playing ? "暂停" : "播放")
			.accessibilityIdentifier("nano." + middle)
			NanoSkip(forward: true, lastTouch: $lastTouch)
		}.position(x: 144, y: 155)
	}

	private func modes(spoken: Bool) -> some View
	{
		HStack(spacing: 0) {
			Button {
				vm.repeatMode = vm.repeatMode.next
			} label: {
				NanoMetalIcon(
					name: vm.repeatMode == .one
						? "repeat.1" : "repeat",
					active: vm.repeatMode != .off
				)
				.frame(width: 96, height: 66).contentShape(
					Rectangle())
			}
			.accessibilityLabel("重复").accessibilityValue(
				vm.repeatMode.rawValue
			)
			.accessibilityIdentifier("nano.repeat")
			if spoken {
				skipInterval(-30)
				skipInterval(30)
			} else {
				Button {
					nano.playMix(player: vm)
				} label: {
					NanoMetalIcon(name: "atom", size: 50)
						.frame(width: 96, height: 66)
						.contentShape(Rectangle())
				}
				.accessibilityIdentifier("nano.genius")
				.accessibilityLabel("模拟 Genius 混曲")
				Button {
					vm.shuffleEnabled.toggle()
				} label: {
					NanoMetalIcon(
						name: "shuffle",
						active: vm.shuffleEnabled
					)
					.frame(width: 96, height: 66)
					.contentShape(Rectangle())
				}
				.accessibilityIdentifier("nano.shuffle")
				.accessibilityLabel("随机播放")
				.accessibilityValue(
					vm.shuffleEnabled ? "开启" : "关闭")
			}
		}.position(x: 144, y: 155)
	}

	private func skipInterval(_ seconds: Double) -> some View
	{
		Button {
			vm.stepTime(seconds, withinTrack: true)
		} label: {
			NanoMetalIcon(
				name: seconds > 0
					? "goforward.30" : "gobackward.30"
			)
			.frame(width: 96, height: 66).contentShape(Rectangle())
		}.accessibilityLabel(seconds > 0 ? "前进 30 秒" : "后退 30 秒")
	}
}

private struct NanoCover: View {
	let song: Song
	var body: some View {
		ZStack {
			LinearGradient(
				colors: [
					Color(white: 0.27), Color(white: 0.09)
				], startPoint: .top, endPoint: .bottom)
			PairedNotes().fill(Color(white: 0.68)).frame(
				width: 148, height: 174)
			if let art = song.artwork {
				Image(uiImage: art).resizable().scaledToFill()
			} else if let art = song.musicArtwork {
				ArtworkImage(art, width: 288, height: 288)
			}
		}.frame(width: 288, height: 288).clipped().accessibilityHidden(
			true)
	}
}

private struct NanoSkip: View {
	@EnvironmentObject private var vm: MusicPlayerViewModel
	@Environment(\.nanoActive) private var active
	let forward: Bool
	@Binding var lastTouch: Int
	@GestureState private var pressing = false
	@State private var lastRestart: Date?
	@State private var seeking = false

	var body: some View {
		let symbol = forward ? "forward.end.fill" : "backward.end.fill"
		NanoMetalIcon(name: symbol, size: 40)
			.opacity(pressing ? 0.6 : 1)
			.frame(width: 96, height: 88)
			.contentShape(Rectangle())
			.gesture(
				DragGesture(minimumDistance: 0)
					.updating($pressing) { event, down, _ in
						down =
							hypot(
								event
									.translation
									.width,
								event
									.translation
									.height)
							< 14
					}
					.onEnded { event in
						if !seeking
							&& hypot(
								event
									.translation
									.width,
								event
									.translation
									.height)
								< 14 {
							skip()
						}
					}
			)
			.task(id: pressing && active) {
				seeking = false
				guard pressing && active else {
					return
				}
				do {
					try await Task.sleep(
						for: .milliseconds(450))
					while !Task.isCancelled {
						seeking = true
						lastTouch += 1
						vm.stepTime(
							forward ? 2 : -2,
							withinTrack: true)
						try await Task.sleep(
							for: .milliseconds(160))
					}
				} catch {}
			}
			.accessibilityElement(children: .ignore)
			.accessibilityAddTraits(.isButton)
			.accessibilityLabel(forward ? "下一首" : "上一首")
			.accessibilityIdentifier("nano." + symbol)
			.accessibilityAction { skip() }
	}

	private func skip()
	{
		lastTouch += 1
		if forward {
			vm.next_song()
		} else if let restart = lastRestart,
			Date().timeIntervalSince(restart) < 0.65 {
			lastRestart = nil
			vm.previous_song()
		} else {
			lastRestart = .now
			vm.seek(to: 0)
		}
	}
}

private struct NanoScrubber: View {
	@EnvironmentObject private var vm: MusicPlayerViewModel
	@State private var preview: Double?
	@State private var previousX: CGFloat?
	@GestureState private var scrubbing = false

	var body: some View {
		let duration = max(0.01, vm.duration)
		let time = preview ?? vm.current_time
		VStack(spacing: 0) {
			HStack {
				Text(playbackTime(time, padMinutes: true))
					.accessibilityIdentifier("nano.elapsed")
				Spacer()
				Text(
					"-"
						+ playbackTime(
							duration - time,
							padMinutes: true))
			}
			.monospacedDigit().font(
				.system(size: 17, weight: .bold)
			).shadow(radius: 1)
			NanoMeter(fraction: time / duration)
		}
		.frame(width: 256, height: 54)
		.contentShape(Rectangle())
		.gesture(
			DragGesture(minimumDistance: 0)
				.updating($scrubbing) { _, value, _ in
					value = true
				}
				.onChanged { event in
					let x = event.location.x
					let fraction = NanoScrub.fraction(
						x: x, previousX: previousX,
						previous: time / duration,
						rise: -event.translation.height,
						width: 256)
					preview = fraction * duration
					previousX = x
				}
				.onEnded { _ in
					if let preview {
						vm.seek(to: preview)
					}
					reset()
				}
		)
		.onChange(of: scrubbing) { _, down in
			if !down {
				reset()
			}
		}
		.onChange(of: vm.playbackEntry) { reset() }
		.accessibilityElement(children: .contain)
		.accessibilityLabel("播放进度")
		.accessibilityIdentifier("nano.progress")
		.accessibilityAdjustableAction { direction in
			vm.stepTime(
				direction == .increment ? 5 : -5,
				withinTrack: true)
		}
	}
	private func reset()
	{
		preview = nil
		previousX = nil
	}
}

struct NanoTrackInfo: View {
	@EnvironmentObject private var vm: MusicPlayerViewModel
	@EnvironmentObject private var nano: NanoState
	private var album: TrackGroup {
		vm.groups(.albums).first {
			$0.indices.contains(vm.current_song_index)
		} ?? vm.queue.group
	}
	var body: some View {
		VStack(spacing: 0) {
			HStack(spacing: 0) {
				ForEach(1 ... 5, id: \.self) { index in
					Image(
						systemName: index
							<= vm.currentRating
							? "star.fill"
							: "circle.fill"
					)
					.font(
						.system(
							size: index
								<= vm
								.currentRating
								? 33 : 10)
					)
					.foregroundStyle(
						index <= vm.currentRating
							? Color.white : .gray
					)
					.frame(width: 48, height: 60)
				}
			}
			.frame(width: 288, height: 60).background(
				NanoGlassStrip()
			).contentShape(Rectangle())
			.gesture(
				DragGesture(minimumDistance: 0).onChanged {
					value in
					vm.rate(
						Int(
							((value.location.x - 24)
								/ 48).rounded(
									.up)))
				}
			)
			.accessibilityElement(children: .ignore)
			.accessibilityLabel("评分").accessibilityValue(
				"\(vm.currentRating) 星"
			)
			.accessibilityIdentifier("nano.rating")
			.accessibilityAdjustableAction {
				vm.rate(
					vm.currentRating
						+ ($0 == .increment ? 1 : -1))
			}
			NanoTracks(group: album, inspecting: true)
				.frame(maxHeight: .infinity)
				.background(.white).foregroundStyle(.black)
				.environment(\.colorScheme, .light)
		}
	}
}
