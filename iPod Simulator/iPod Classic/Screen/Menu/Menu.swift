//
//  Menu.swift
//  iPod Simulator
//
//  Created by 杨哲仁 on 2025/7/7.
//

import SwiftUI
import UIKit
import Foundation

// MARK: - 主菜单视图
struct MainMenuView: View {
	@EnvironmentObject var vm: MusicPlayerViewModel
	@EnvironmentObject var serial: Index
	@EnvironmentObject var menu_case: MenuCase
	@EnvironmentObject var menu_controller: MenuController
	@StateObject var monitor = BatteryMonitor()
	@StateObject private var battery_monitor = BatteryMonitor()
	@State private var split_menu_settled = true

	var body: some View {
		ZStack {
			RoundedRectangle(cornerRadius: 1)
				.fill(Color.white)
				.frame(width: 288, height: 216)

			current_page

			if let letter = menu_case.fast_scroll_letter {
				Text(letter)
					.font(
						.custom(
							"MyriadPro-Regular",
							size: 54)
					)
					.foregroundStyle(.white)
					.frame(width: 92, height: 92)
					.background(Color.black.opacity(0.72))
					.clipShape(
						RoundedRectangle(
							cornerRadius: 10)
					)
					.transition(.opacity)
					.zIndex(2_000)
			}
		}
		.frame(width: 288, height: 216)
		.clipShape(RoundedRectangle(cornerRadius: 1))
		.onChange(of: menu_case.menu_state) { _, new_state in
			guard new_state == .music,
				menu_case.is_merging_from_cover_flow
			else {
				return
			}
			split_menu_settled = false
			DispatchQueue.main.async {
				withAnimation(ClassicMotion.menu_transition) {
					split_menu_settled = true
				}
			}
		}
	}

	@ViewBuilder
	private var current_page: some View {
		switch menu_case.menu_state {
		case .root, .music, .random:
			split_menu_page(
				items: current_split_menu_items,
				preview: current_split_preview_kind)
		case .songs:
			VStack(spacing: 0) {
				TopBarView(
					current_menu_title: current_menu_title)
				Allsongs()
			}
		case .now_playing:
			VStack(spacing: 0) {
				TopBarView(
					current_menu_title: current_menu_title)
				MusicPlaying(vm: vm)
			}
		case .video:
			VideoView()
		case .picture:
			VStack(spacing: 0) {
				TopBarView(
					current_menu_title: current_menu_title)
				PictureView()
			}
		case .coverflow:
			VStack(spacing: 0) {
				TopBarView(
					current_menu_title: current_menu_title)
				CoverFlowEffect()
					.environmentObject(menu_controller)
			}
		}
	}

	private func split_menu_page(
		items: [String], preview: ClassicPreviewKind
	) -> some View
	{
		HStack(spacing: 0) {
			ZStack {
				VStack(alignment: .leading, spacing: 0) {
					TopBarView(
						current_menu_title:
							current_menu_title
					)
					.frame(width: 144)

					menu_list(items: items)
						.frame(width: 144)
						.frame(
							maxHeight: .infinity,
							alignment: .top)
				}
				.frame(width: 144, height: 216)
				.background(Color.white)
				.id(menu_case.menu_state)
				.transition(split_menu_transition)
			}
			.frame(width: 144, height: 216)
			.clipped()
			.zIndex(1)
			.offset(
				x: menu_case.is_merging_from_cover_flow
					&& !split_menu_settled ? -144 : 0)

			RandomCoverView(kind: preview)
				.frame(width: 144, height: 216)
				.offset(
					x: menu_case.is_merging_from_cover_flow
						&& !split_menu_settled ? 144 : 0
				)
		}
		.frame(width: 288, height: 216)
		.overlay(alignment: .topLeading) {
			LinearGradient(
				colors: [.black.opacity(0.22), .clear],
				startPoint: .leading,
				endPoint: .trailing
			)
			.frame(width: 4, height: 192)
			.offset(x: 144, y: 24)
			.allowsHitTesting(false)
		}
	}

	private var root_preview_kind: ClassicPreviewKind {
		switch serial.selected_index {
		case 0:
			return .music
		case 1:
			return .video
		case 2:
			return .photos
		case 3:
			return .shuffle
		default:
			return .now_playing
		}
	}

	private var current_split_menu_items: [String] {
		switch menu_case.menu_state {
		case .root:
			return menu_case.root_items
		case .music:
			return menu_case.music_items
		case .random:
			return menu_case.random_items
		default:
			return []
		}
	}

	private var current_split_preview_kind: ClassicPreviewKind {
		switch menu_case.menu_state {
		case .root:
			return root_preview_kind
		case .music:
			return .music
		case .random:
			return .shuffle
		default:
			return .now_playing
		}
	}

	private var split_menu_transition: AnyTransition {
		switch menu_case.navigation_direction {
		case .forward:
			return .asymmetric(
				insertion: .move(edge: .trailing),
				removal: .move(edge: .leading)
			)
		case .backward:
			return .asymmetric(
				insertion: .move(edge: .leading),
				removal: .move(edge: .trailing)
			)
		}
	}

	// MARK: - 菜单列表
	func menu_list(items: [String]) -> some View
	{
		VStack(alignment: .leading, spacing: 0) {
			ForEach(items.indices, id: \.self) { index in
				let item = items[index]
				let is_selected = index == serial.selected_index
				let bg_color: AnyView =
					is_selected
					? AnyView(
						LinearGradient(
							colors: [
								.skyblue, .blue
							], startPoint: .top,
							endPoint: .bottom))
					: AnyView(Color.white)

				HStack {
					Text(item)
						.font(
							.custom(
								"MyriadPro-Regular",
								size: 15)
						)
						.lineLimit(1)
						.truncationMode(.tail)
						.foregroundColor(
							is_selected
								? .white
								: .black)

					Spacer()

					if is_selected {
						Image(
							systemName:
								"chevron.right"
						)
						.foregroundColor(.white)
					}
				}
				.padding(.horizontal, 5)
				.frame(height: 24)
				.background(bg_color)
			}
			.onAppear {
				menu_controller.on_tap_action = { index in
					handle_tap(index: index)
				}
			}
		}
		.onAppear {
			serial.selected_index = 0
		}
	}

	// MARK: 全屏菜单
	func full_screen_menu() -> some View
	{
		VStack(alignment: .leading) {
			ScrollView {
				ForEach(0 ..< 15, id: \.self) { i in
					let is_selected =
						i == serial.selected_index
					HStack(alignment: .top) {
						Rectangle()
							.fill(Color.gray)
							.frame(
								width: 40,
								height: 40)
						VStack(
							alignment: .leading,
							spacing: 4
						) {
							Text("Title")
								.font(.body)
								.lineLimit(1)
								.truncationMode(
									.tail)
							Text("Artist - Album")
								.font(.caption)
								.foregroundColor(
									.gray)
						}
						Spacer()
						if is_selected {
							Image(
								systemName:
									"chevron.right"
							)
							.foregroundColor(.white)
						}
					}
					.padding(.horizontal)
					.frame(height: 48)
				}
			}
		}
		.onAppear {
			serial.selected_index = 0
		}
		.frame(width: 288, height: 216)
	}

	var current_menu_title: String {
		switch menu_case.menu_state {
		case .root:
			return "iPod"
		case .music:
			return "音乐"
		case .songs:
			return "歌曲"
		case .now_playing:
			return "正在播放"
		case .video:
			return "视频"
		case .picture:
			return "图片"
		case .random:
			return "随机播放"
		case .coverflow:
			return "Cover Flow"
		}
	}

	func handle_tap(index: Int)
	{
		if menu_case.menu_state == .root {
			switch index {
			case 0:
				menu_case.navigate(to: .music)
			case 1:
				menu_case.navigate(to: .video)
			case 2:
				menu_case.navigate(to: .picture)
			case 3:
				menu_case.navigate(to: .random)
			case 4:
				menu_case.navigate(to: .now_playing)
			default:
				break
			}
		} else if menu_case.menu_state == .music {
			switch index {
			case 0:
				menu_case.selected_index = 0
				menu_case.cover_flow_song_index = 0
				menu_case.is_cover_flow_album_open = false
				menu_case.navigate(to: .coverflow)
			case 1:
				menu_case.navigate(to: .songs)
			default:
				break
			}
		} else if menu_case.menu_state == .random {
			switch index {
			case 0:
				vm.playback_mode = .shuffle
			case 1:
				vm.playback_mode = .repeat_all
			default:
				break
			}
		}
	}
}

#Preview() {
	let vm = MusicPlayerViewModel()

	ContentView()
		.environmentObject(vm)
}
