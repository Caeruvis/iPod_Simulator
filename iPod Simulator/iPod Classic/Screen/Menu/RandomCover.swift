//
//  RandomCover.swift
//  iPod Simulator
//
//  Created by 杨哲仁 on 2025/7/26.
//

import SwiftUI
import Combine

enum ClassicPreviewKind: Equatable {
	case music
	case video
	case photos
	case shuffle
	case now_playing
	case settings
}

struct RandomCoverView: View {
	@EnvironmentObject var vm: MusicPlayerViewModel
	@EnvironmentObject private var menu: MenuCase

	let kind: ClassicPreviewKind

	@State private var current_index = 0
	@State private var motion_phase = false

	private let preview_timer = Timer.publish(
		every: 4, on: .main, in: .common
	).autoconnect()

	private var previewCount: Int {
		switch kind {
		case .music, .shuffle:
			vm.artworkIndices.count
		case .now_playing:
			vm.current_song?.hasArtwork == true ? 1 : 0
		case .photos:
			vm.pictures.count
		case .video:
			vm.videos.count
		case .settings:
			0
		}
	}

	@ViewBuilder private var preview: some View {
		let index = min(current_index, max(previewCount - 1, 0))
		switch kind {
		case .photos:
			MediaThumbnail(url: vm.pictures[index])
		case .video:
			MediaThumbnail(url: vm.videos[index], video: true)
		case .music, .shuffle:
			TrackArtwork(
				song: vm.songs[vm.artworkIndices[index]],
				size: 216)
		case .now_playing:
			TrackArtwork(song: vm.current_song, size: 216)
		case .settings:
			EmptyView()
		}
	}

	var body: some View {
		ZStack {
			Color(white: 0.9)
			if previewCount == 0 {
				empty_preview
			} else {
				preview
					.frame(width: 144, height: 216)
					.scaleEffect(motion_phase ? 1.13 : 1.04)
					.offset(
						x: motion_phase ? 5 : -5,
						y: motion_phase ? -3 : 3
					)
					.id(current_index)
					.transition(.opacity)
					.animation(
						.linear(duration: 4),
						value: motion_phase)
			}
		}
		.clipped()
		.onAppear { motion_phase = true }
		.onChange(of: kind) { _, _ in current_index = 0 }
		.onReceive(preview_timer) { _ in
			guard previewCount > 0 else {
				return
			}
			if previewCount > 1 {
				withAnimation(.easeInOut(duration: 0.55)) {
					current_index =
						(current_index + 1)
						% previewCount
				}
			}
			motion_phase.toggle()
		}
	}

	@ViewBuilder
	private var empty_preview: some View {
		VStack(spacing: 8) {
			Image(systemName: placeholder_icon)
				.font(.system(size: 44, weight: .light))
			Text(menu.label(placeholder_title))
				.font(.custom("MyriadPro-Regular", size: 12))
		}
		.foregroundStyle(Color(white: 0.42))
	}

	private var placeholder_icon: String {
		switch kind {
		case .music, .shuffle, .now_playing:
			return "music.note"
		case .settings:
			return "gearshape.fill"
		case .video:
			return "film"
		case .photos:
			return "photo"
		}
	}

	private var placeholder_title: String {
		switch kind {
		case .music:
			return "音乐"
		case .settings:
			return "设置"
		case .video:
			return "视频"
		case .photos:
			return "照片"
		case .shuffle:
			return "随机播放"
		case .now_playing:
			return "正在播放"
		}
	}
}
