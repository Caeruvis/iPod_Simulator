//
//  RandomCover.swift
//  iPod Simulator
//
//  Created by 杨哲仁 on 2025/7/26.
//

import SwiftUI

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

	@Environment(\.accessibilityReduceMotion) private var reduceMotion
	@State private var start = Date()

	private var previewCount: Int {
		switch kind {
		case .music:
			vm.albumArtworkIndices.count
		case .shuffle:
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

	@ViewBuilder private func preview(at index: Int) -> some View
	{
		switch kind {
		case .photos:
			MediaThumbnail(resource: vm.pictures[index])
		case .video:
			MediaThumbnail(resource: vm.videos[index], video: true)
		case .music, .shuffle:
			let indices =
				kind == .music
				? vm.albumArtworkIndices : vm.artworkIndices
			ClassicArtwork(
				song: vm.songs[indices[index]], size: 216)
		case .now_playing:
			ClassicArtwork(song: vm.current_song, size: 216)
		case .settings:
			EmptyView()
		}
	}

	var body: some View {
		ZStack {
			Color(white: 0.9)
			if previewCount == 0 {
				if !vm.songs.isEmpty
					&& (kind == .music || kind == .shuffle
						|| kind == .now_playing) {
					ClassicMissingArtwork().frame(
						width: 216, height: 216)
				} else {
					empty_preview
				}
			} else if reduceMotion {
				preview(at: 0)
			} else {
				// Keep the pan on its own clock. An implicit four-second animation
				// would also interpolate the menu's offset when returning from Cover Flow.
				TimelineView(
					.animation(minimumInterval: 1.0 / 30)
				) { context in
					let elapsed = max(
						0,
						context.date.timeIntervalSince(
							start))
					previews(at: elapsed)
				}
			}
		}
		.frame(width: 144, height: 216)
		.clipped()
		.onChange(of: kind) { start = Date() }
	}

	private func previews(at time: TimeInterval) -> some View
	{
		let slot = Int(time / 4)
		let phase = time - Double(slot * 4)
		let count = previewCount
		let fade = min(1, max(0, (phase - 3.45) / 0.55))
		let progress = (1 - cos(.pi * time / 4)) / 2
		return ZStack {
			if count == 1 {
				preview(at: 0)
			} else if count > 1 {
				ForEach(slot ... (slot + 1), id: \.self) {
					number in
					preview(at: number % count)
						.opacity(
							number == slot
								? 1 : fade)
				}
			}
		}
		.frame(width: 144, height: 216)
		.scaleEffect(1.04 + 0.09 * progress)
		.offset(x: 10 * progress - 5, y: 3 - 6 * progress)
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
