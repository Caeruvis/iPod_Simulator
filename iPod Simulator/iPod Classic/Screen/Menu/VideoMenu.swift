//
//  VideoMenu.swift
//  iPod Simulator
//
//  Created by 杨哲仁 on 2025/9/7.
//

import SwiftUI
import AVFoundation
import UIKit

struct VideoView: View {
	@EnvironmentObject var menu_controller: MenuController
	@StateObject private var battery_monitor = BatteryMonitor()

	@State private var video_player: AVPlayer?
	@State private var controls_visible = false
	@State private var video_is_playing = false
	@State private var hide_controls_task: Task<Void, Never>?

	private let columns = Array(
		repeating: GridItem(.flexible(), spacing: 4), count: 4)

	var body: some View {
		ZStack {
			if menu_controller.menu_case.is_playing {
				video_playback
			} else {
				video_library
			}
		}
		.frame(width: 288, height: 216)
		.clipped()
		.onAppear {
			menu_controller.menu_case.video_items =
				load_videos_from_bundle()
			install_center_button_action()
		}
		.onChange(of: menu_controller.menu_case.is_playing) {
			_, is_playing in
			if !is_playing {
				stop_video()
			}
		}
		.onDisappear(perform: stop_video)
	}

	private var video_library: some View {
		VStack(spacing: 0) {
			TopBarView(current_menu_title: "视频")

			ScrollView {
				LazyVGrid(columns: columns, spacing: 4) {
					ForEach(
						menu_controller.menu_case
							.video_items.indices,
						id: \.self
					) { index in
						VideoThumbnailView(
							url: menu_controller
								.menu_case
								.video_items[
									index]
						)
						.aspectRatio(
							1, contentMode: .fill
						)
						.clipped()
						.overlay {
							RoundedRectangle(
								cornerRadius: 3
							)
							.stroke(
								menu_controller
									.serial
									.selected_index
									== index
									? Color
										.blue
									: .clear,
								lineWidth: 3
							)
						}
						.onTapGesture {
							menu_controller.serial
								.selected_index =
								index
						}
					}
				}
				.padding(4)
			}
			.frame(height: 192)
		}
		.background(Color.white)
	}

	private var video_playback: some View {
		ZStack {
			Color.black

			ClassicVideoSurface(player: video_player)

			if controls_visible {
				VStack(spacing: 0) {
					video_top_bar
						.transition(.move(edge: .top))

					Spacer()

					video_bottom_bar
						.transition(
							.move(edge: .bottom))
				}
			}
		}
	}

	private var video_top_bar: some View {
		HStack(spacing: 7) {
			Text(
				menu_controller.menu_case.current_video?
					.deletingPathExtension()
					.lastPathComponent ?? "视频"
			)
			.font(.custom("MyriadPro-Regular", size: 12))
			.foregroundStyle(.white)
			.lineLimit(1)

			Spacer(minLength: 4)

			Image(
				systemName: video_is_playing
					? "pause.fill" : "play.fill"
			)
			.font(.system(size: 10))
			.foregroundStyle(.white)

			BatteryIcon(
				monitor: battery_monitor,
				level: CGFloat(battery_monitor.battery_level),
				is_low_power_mode: battery_monitor
					.is_low_power_mode
			)
			.scaleEffect(0.72)
			.frame(width: 23)
		}
		.padding(.horizontal, 7)
		.frame(height: 27)
		.background(Color.black.opacity(0.76))
	}

	private var video_bottom_bar: some View {
		TimelineView(.periodic(from: .now, by: 0.25)) { _ in
			let current = video_player?.currentTime().seconds ?? 0
			let duration =
				video_player?.currentItem?.duration.seconds ?? 0
			let safe_current =
				current.isFinite ? max(current, 0) : 0
			let safe_duration =
				duration.isFinite ? max(duration, 0) : 0
			let progress =
				safe_duration > 0
				? safe_current / safe_duration : 0

			VStack(spacing: 3) {
				GeometryReader { proxy in
				  ZStack(alignment: .leading) {
				    Rectangle().fill(
				      Color.white.opacity(
				        0.32))
				    Rectangle()
				      .fill(Color.white)
				      .frame(
				        width: proxy
				          .size
				          .width
				          * progress
				      )
				  }
				}
				.frame(height: 5)

				HStack {
					Text(format_time(safe_current))
					Spacer()
					Text(
						"-"
							+ format_time(
								max(
									safe_duration
										- safe_current,
									0)))
				}
				.font(.system(size: 9, design: .monospaced))
				.foregroundStyle(.white)
			}
			.padding(.horizontal, 9)
			.padding(.vertical, 5)
			.frame(height: 31)
			.background(Color.black.opacity(0.76))
		}
	}

	private func install_center_button_action()
	{
		menu_controller.on_tap_action = { selected_index in
			if menu_controller.menu_case.is_playing {
				if controls_visible {
					toggle_play_pause()
				} else {
					reveal_controls()
				}
			} else {
				play_video(at: selected_index)
			}
		}
	}

	private func play_video(at index: Int)
	{
		guard
			menu_controller.menu_case.video_items.indices.contains(
				index)
		else {
			return
		}
		let url = menu_controller.menu_case.video_items[index]
		let player = AVPlayer(url: url)

		video_player = player
		menu_controller.menu_case.current_video = url
		menu_controller.menu_case.is_playing = true
		video_is_playing = true
		player.play()
		reveal_controls()
	}

	private func toggle_play_pause()
	{
		guard let player = video_player else {
			return
		}

		if video_is_playing {
			player.pause()
			video_is_playing = false
		} else {
			player.play()
			video_is_playing = true
		}
		reveal_controls()
	}

	private func reveal_controls()
	{
		withAnimation(ClassicMotion.video_controls) {
			controls_visible = true
		}

		hide_controls_task?.cancel()
		hide_controls_task = Task { @MainActor in
			try? await Task.sleep(for: .seconds(2.5))
			guard !Task.isCancelled else {
				return
			}
			withAnimation(ClassicMotion.video_controls) {
				controls_visible = false
			}
		}
	}

	private func stop_video()
	{
		hide_controls_task?.cancel()
		video_player?.pause()
		video_player = nil
		video_is_playing = false
		controls_visible = false
	}

	private func load_videos_from_bundle() -> [URL]
	{
		["mp4", "mov", "m4v", "avi", "mkv"]
			.flatMap {
				Bundle.main.urls(
					forResourcesWithExtension: $0,
					subdirectory: nil) ?? []
			}
	}

	private func format_time(_ time: TimeInterval) -> String
	{
		let seconds = Int(time.rounded(.down))
		return String(format: "%d:%02d", seconds / 60, seconds % 60)
	}
}

private struct ClassicVideoSurface: UIViewRepresentable {
	let player: AVPlayer?

	func makeUIView(context: Context) -> PlayerSurfaceView
	{
		PlayerSurfaceView()
	}

	func updateUIView(_ ui_view: PlayerSurfaceView, context: Context)
	{
		ui_view.player = player
	}

	final class PlayerSurfaceView: UIView {
		override static var layerClass: AnyClass { AVPlayerLayer.self }

		var player_layer: AVPlayerLayer {
			layer as! AVPlayerLayer
		}

		var player: AVPlayer? {
			get {
				player_layer.player
			}
			set {
				player_layer.player = newValue
				player_layer.videoGravity = .resizeAspect
			}
		}
	}
}

struct VideoThumbnailView: View {
	let url: URL

	var body: some View {
		if let image = thumbnail(for: url) {
			Image(uiImage: image)
				.resizable()
				.scaledToFill()
				.frame(
					maxWidth: .infinity,
					maxHeight: .infinity
				)
				.background(Color.gray)
				.clipped()
		} else {
			Color.gray
		}
	}

	private func thumbnail(for url: URL) -> UIImage?
	{
		let asset = AVAsset(url: url)
		let generator = AVAssetImageGenerator(asset: asset)
		generator.appliesPreferredTrackTransform = true
		generator.maximumSize = CGSize(width: 200, height: 200)
		generator.requestedTimeToleranceBefore = .zero
		generator.requestedTimeToleranceAfter = .zero

		do {
			let cg_image = try generator.copyCGImage(
				at: .zero, actualTime: nil)
			return crop_to_square(image: UIImage(cgImage: cg_image))
		} catch {
			return nil
		}
	}

	private func crop_to_square(image: UIImage) -> UIImage
	{
		let size = min(image.size.width, image.size.height)
		let crop_rect = CGRect(
			x: (image.size.width - size) / 2,
			y: (image.size.height - size) / 2,
			width: size,
			height: size
		)
		guard let cg_image = image.cgImage?.cropping(to: crop_rect)
		else {
			return image
		}
		return UIImage(cgImage: cg_image)
	}
}
