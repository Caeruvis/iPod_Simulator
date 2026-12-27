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
	let page: ClassicPage
	@Environment(\.accessibilityReduceMotion) private var reduceMotion
	@EnvironmentObject private var menu: MenuCase
	@EnvironmentObject private var vm: MusicPlayerViewModel
	@StateObject private var battery_monitor = BatteryMonitor()

	var body: some View {
		ZStack {
			if let player = menu.videoPlayer,
				let item = player.currentItem {
				video_playback
					.accessibilityElement(
						children: .contain
					)
					.accessibilityIdentifier(
						"classic.videoPlayer"
					)
					.accessibilityValue(
						menu.videoPlaying
							? "播放中" : "已暂停"
					)
					.onReceive(
						item.publisher(for: \.status)
							.receive(
								on: RunLoop.main
							)
					) { status in
						guard status == .failed,
							player
								=== menu
								.videoPlayer
						else {
							return
						}
						menu.stopVideo()
						vm.playbackError =
							"视频载入失败，请检查文件或网络"
					}
					.onReceive(
						NotificationCenter.default
							.publisher(
								for:
									AVPlayerItem
									.didPlayToEndTimeNotification,
								object: player
									.currentItem
							)
					) { _ in menu.videoEnded() }
					.onReceive(
						NotificationCenter.default
							.publisher(
								for:
									AVPlayerItem
									.failedToPlayToEndTimeNotification,
								object: player
									.currentItem
							)
					) { _ in
						menu.stopVideo()
						vm.playbackError = "视频播放失败"
					}
			} else if menu.current_video != nil {
				ProgressView().accessibilityLabel("加载视频")
			} else {
				VStack(spacing: 0) {
					TopBarView(
						current_menu_title: menu.title(
							for: page.state))
					if vm.videos.isEmpty {
						ClassicEmpty(media: .video)
					} else {
						ClassicMediaGrid(
							files: vm.videos,
							video: true,
							selection: page.cursor
						)
						.frame(
							height: 192,
							alignment: .top)
					}
				}
			}
		}.frame(width: 288, height: 216).clipped()
	}

	private var video_playback: some View {
		ZStack {
			Color.black

			ClassicVideoSurface(player: menu.videoPlayer)

			if menu.videoControls {
				VStack(spacing: 0) {
					video_top_bar
						.transition(
							reduceMotion
								? .identity
								: .move(
									edge:
										.top
								))

					Spacer()

					video_bottom_bar
						.transition(
							reduceMotion
								? .identity
								: .move(
									edge:
										.bottom
								))
				}
			}
		}
	}

	private var video_top_bar: some View {
		HStack(spacing: 7) {
			Text(
				menu.current_video?.title ?? "视频"
			)
			.font(.custom("MyriadPro-Regular", size: 12))
			.foregroundStyle(.white)
			.lineLimit(1)

			Spacer(minLength: 4)

			Image(
				systemName: menu.videoPlaying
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
			let current =
				menu.videoPlayer?.currentTime().seconds ?? 0
			let duration =
				menu.videoPlayer?.currentItem?.duration.seconds
				?? 0
			let safe_current =
				current.isFinite ? max(current, 0) : 0
			let safe_duration =
				duration.isFinite ? max(duration, 0) : 0
			let progress =
				safe_duration > 0
				? min(1, safe_current / safe_duration) : 0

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
						.accessibilityIdentifier(
							"classic.videoTime")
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
