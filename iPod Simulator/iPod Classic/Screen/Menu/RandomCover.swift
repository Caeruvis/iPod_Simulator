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
}

struct RandomCoverView: View {
	@EnvironmentObject var vm: MusicPlayerViewModel

	let kind: ClassicPreviewKind

	@State private var current_index = 0
	@State private var motion_phase = false

	private let preview_timer = Timer.publish(
		every: 4, on: .main, in: .common
	).autoconnect()

	private var preview_images: [UIImage] {
		switch kind {
		case .music:
			return vm.albums.compactMap(\.artwork)
		case .shuffle:
			return vm.songs.compactMap(\.artwork)
		case .now_playing:
			guard !vm.songs.isEmpty else {
				return []
			}
			return vm.current_song?.artwork.map { [$0] } ?? []
		case .photos:
			return load_picture_previews()
		case .video:
			return []
		}
	}

	var body: some View {
		GeometryReader { proxy in
		  let images = preview_images

		  ZStack {
		    Color(white: 0.9)

		    if images.isEmpty {
		      empty_preview
		    } else {
		      Image(
		        uiImage: images[
		          current_index.clamped(
		            to: 0...images
		              .count
		              - 1)]
		      )
		      .resizable()
		      .scaledToFill()
		      .frame(
		        width: proxy.size.width,
		        height: proxy.size.height
		      )
		      .scaleEffect(motion_phase ? 1.13 : 1.04)
		      .offset(
		        x: motion_phase ? 5 : -5,
		        y: motion_phase ? -3 : 3
		      )
		      .id(current_index)
		      .transition(.opacity)
		      .animation(
		        .linear(duration: 4),
		        value: motion_phase
		      )
		      .animation(
		        .easeInOut(duration: 0.55),
		        value: current_index)
		    }
		  }
		  .clipped()
		}
		.onAppear {
			current_index = 0
			motion_phase = true
		}
		.onChange(of: kind) { _, _ in
			current_index = 0
			motion_phase = false
			withAnimation(.linear(duration: 4)) {
				motion_phase = true
			}
		}
		.onReceive(preview_timer) { _ in
			let image_count = preview_images.count
			guard image_count > 0 else {
				return
			}

			if image_count > 1 {
				withAnimation(.easeInOut(duration: 0.55)) {
					current_index =
						(current_index + 1)
						% image_count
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
			Text(placeholder_title)
				.font(.custom("MyriadPro-Regular", size: 12))
		}
		.foregroundStyle(Color(white: 0.42))
	}

	private var placeholder_icon: String {
		switch kind {
		case .music, .shuffle, .now_playing:
			return "music.note"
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

	private func load_picture_previews() -> [UIImage]
	{
		["jpg", "jpeg", "png", "heic", "heif"]
			.flatMap {
				Bundle.main.urls(
					forResourcesWithExtension: $0,
					subdirectory: nil) ?? []
			}
			.compactMap { UIImage(contentsOfFile: $0.path) }
	}
}

#Preview {
	RandomCoverView(kind: .music)
		.frame(width: 144, height: 216)
		.environmentObject(MusicPlayerViewModel())
}
