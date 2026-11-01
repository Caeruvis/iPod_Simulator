//
//  ClassicInterface.swift
//  iPod Simulator
//
//  Created by 杨哲仁 on 2025/6/17.
//

import SwiftUI

// MARK: - Index 光标位置
class Index: ObservableObject {
	@Published var selected_index: Int = 0
}

// MARK: - 菜单状态枚举
enum MenuState: Hashable {
	case root, music, songs, now_playing
	case video, picture, random, coverflow
}

enum ClassicNavigationDirection {
	case forward
	case backward
}

enum ClassicMotion {
	// Apple 未公开精确时长；这些参数用于后续按实机录像校准。
	static let menu_transition = Animation.easeInOut(duration: 0.24)
	static let cover_browse = Animation.easeInOut(duration: 0.26)
	static let cover_open = Animation.easeInOut(duration: 0.48)
	static let video_controls = Animation.easeOut(duration: 0.2)
}

// MARK: - 菜单数据与状态
class MenuCase: ObservableObject {
	@Published var menu_state: MenuState = .root
	@Published var root_items = ["音乐", "视频", "照片", "随机播放歌曲", "正在播放"]
	@Published var music_items = ["Cover Flow", "歌曲"]
	@Published var songs_items = []
	@Published var random_items = ["开启", "关闭"]
	@Published var video_items: [URL] = []
	@Published var picture_items: [URL] = []
	@Published var selected_index: Int = 0
	@Published var is_cover_flow_album_open: Bool = false
	@Published var cover_flow_song_index: Int = 0
	@Published var current_video: URL? = nil
	@Published var is_playing: Bool = false
	@Published var is_picture_open: Bool = false
	@Published var navigation_direction: ClassicNavigationDirection =
		.forward
	@Published var is_merging_from_cover_flow: Bool = false
	@Published var fast_scroll_letter: String? = nil
	private var navigation_stack: [MenuState] = []

	func navigate(to state: MenuState)
	{
		guard state != menu_state else {
			return
		}
		navigation_stack.append(menu_state)
		navigation_direction = .forward
		is_merging_from_cover_flow = false
		withAnimation(ClassicMotion.menu_transition) {
			menu_state = state
		}
	}

	func navigate_back(
		to state: MenuState, merge_from_cover_flow: Bool = false
	)
	{
		let destination = navigation_stack.popLast() ?? state
		navigation_direction = .backward
		is_merging_from_cover_flow = merge_from_cover_flow
		withAnimation(ClassicMotion.menu_transition) {
			menu_state = destination
		}

		if merge_from_cover_flow {
			DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
				[weak self] in
				self?.is_merging_from_cover_flow = false
			}
		}
	}
}

// MARK: - 菜单控制器
class MenuController: ObservableObject {
	@Published var serial: Index
	@Published var menu_case: MenuCase

	var on_tap_action: ((Int) -> Void)?

	init(serial: Index, menu_case: MenuCase)
	{
		self.serial = serial
		self.menu_case = menu_case
	}

	func handle_tap()
	{
		on_tap_action?(serial.selected_index)
	}
}

class MenuButton: ObservableObject {
	@Published var serial: Index
	@Published var menu_case: MenuCase

	var on_tap_action: ((Int) -> Void)?

	init(serial: Index, menu_case: MenuCase)
	{
		self.serial = serial
		self.menu_case = menu_case
	}

	func handle_tap()
	{
		on_tap_action?(serial.selected_index)

		switch menu_case.menu_state {
		case .root:
			// 在根菜单，按 MENU 没反应
			break
		case .music, .video, .now_playing, .random:
			if menu_case.menu_state == .video, menu_case.is_playing {
				menu_case.is_playing = false
				menu_case.current_video = nil
			} else {
				menu_case.navigate_back(to: .root)
			}
		case .picture:
			if menu_case.is_picture_open {
				menu_case.is_picture_open = false
			} else {
				menu_case.navigate_back(to: .root)
			}
		case .coverflow:
			if menu_case.is_cover_flow_album_open {
				withAnimation(ClassicMotion.cover_open) {
					menu_case.is_cover_flow_album_open =
						false
					menu_case.cover_flow_song_index = 0
				}
			} else {
				menu_case.navigate_back(
					to: .music, merge_from_cover_flow: true)
			}
		case .songs:
			menu_case.navigate_back(to: .music)
		}
	}
}

// MARK: - iPod 主体
struct iPodClassic: View {
	@EnvironmentObject var vm: MusicPlayerViewModel
	@StateObject var serial: Index
	@StateObject var menu_case: MenuCase
	@StateObject var menu_controller: MenuController
	@StateObject var menu_button: MenuButton
	@State private var last_wheel_step_date = Date.distantPast
	@State private var consecutive_fast_steps = 0
	@State private var fast_scroll_hide_task: Task<Void, Never>?

	init()
	{
		let serial = Index()
		let menu_case = MenuCase()
		_serial = StateObject(wrappedValue: serial)
		_menu_case = StateObject(wrappedValue: menu_case)
		_menu_controller = StateObject(
			wrappedValue: MenuController(
				serial: serial, menu_case: menu_case))
		_menu_button = StateObject(
			wrappedValue: MenuButton(
				serial: serial, menu_case: menu_case))
	}

	var body: some View {
		ZStack(alignment: .top) {
			RoundedRectangle(
				cornerSize: CGSize(width: 30, height: 30)
			)
			.frame(width: 339.9, height: 569.25)
			.foregroundStyle(.silver)
			.overlay(
				RoundedRectangle(cornerRadius: 30)
					.fill(
						LinearGradient(
							gradient: Gradient(
								colors: [
									Color
										.white
										.opacity(
											0.4
										),
									Color
										.clear
								]),
							startPoint: .top,
							endPoint: .center
						)
					)
					.blendMode(.screen)
			)
			.shadow(color: .grey, radius: 10)

			VStack(spacing: 20) {
				Screen()
					.frame(height: 275)
					.environmentObject(serial)
					.environmentObject(vm)
					.environmentObject(menu_case)
					.environmentObject(menu_controller)
					.environmentObject(menu_button)

				ClickWheel { delta in
					switch menu_case.menu_state {
					case .root:
						serial.selected_index =
							(serial.selected_index
							+ delta).clamped(
								to: 0
									... menu_case
									.root_items
									.count
									- 1)
					case .music:
						serial.selected_index =
							(serial.selected_index
							+ delta).clamped(
								to: 0
									... menu_case
									.music_items
									.count
									- 1)
					case .coverflow:
						guard !vm.albums.isEmpty else {
							break
						}

						if menu_case
							.is_cover_flow_album_open {
							let album = vm.albums[
								menu_case
									.selected_index
									.clamped(
										to:
											0
											... vm
											.albums
											.count
											- 1
									)]
							guard
								!album
									.song_indices
									.isEmpty
							else {
								break
							}
							menu_case
								.cover_flow_song_index =
								(menu_case
								.cover_flow_song_index
								+ delta)
								.clamped(
									to: 0
										... album
										.song_indices
										.count
										- 1
								)
						} else {
							menu_case
								.selected_index =
								(menu_case
								.selected_index
								+ delta)
								.clamped(
									to: 0
										... vm
										.albums
										.count
										- 1
								)
							menu_case
								.cover_flow_song_index =
								0
						}
					case .video:
						serial.selected_index =
							(serial.selected_index
							+ delta).clamped(
								to: 0
									... menu_case
									.video_items
									.count
									- 1)
					case .picture:
						serial.selected_index =
							(serial.selected_index
							+ delta).clamped(
								to: 0
									... menu_case
									.picture_items
									.count
									- 1)
					case .songs:
						handle_song_rotation(delta)
					case .random:
						serial.selected_index =
							(serial.selected_index
							+ delta).clamped(
								to: 0
									... menu_case
									.random_items
									.count
									- 1)
					default:
						break
					}
				}
				.environmentObject(menu_controller)
				.environmentObject(menu_case)
				.environmentObject(menu_button)
			}
		}
	}

	private func handle_song_rotation(_ delta: Int)
	{
		guard !vm.songs.isEmpty else {
			return
		}

		let now = Date()
		if now.timeIntervalSince(last_wheel_step_date) < 0.13 {
			consecutive_fast_steps += 1
		} else {
			consecutive_fast_steps = 0
		}
		last_wheel_step_date = now

		if vm.songs.count > 100, consecutive_fast_steps >= 4 {
			jump_to_adjacent_initial(delta)
		} else {
			serial.selected_index = (serial.selected_index + delta)
				.clamped(to: 0 ... vm.songs.count - 1)
		}
	}

	private func jump_to_adjacent_initial(_ delta: Int)
	{
		var groups: [(letter: String, index: Int)] = []

		for (index, song) in vm.songs.enumerated() {
			let letter = leading_initial(for: song.name)
			if groups.last?.letter != letter {
				groups.append((letter, index))
			}
		}

		guard !groups.isEmpty else {
			return
		}
		let current_group =
			groups.lastIndex { $0.index <= serial.selected_index }
			?? 0
		let target_group = (current_group + delta).clamped(
			to: 0 ... groups.count - 1)
		serial.selected_index = groups[target_group].index
		menu_case.fast_scroll_letter = groups[target_group].letter

		fast_scroll_hide_task?.cancel()
		fast_scroll_hide_task = Task { @MainActor in
			try? await Task.sleep(for: .seconds(1))
			guard !Task.isCancelled else {
				return
			}
			withAnimation(.easeOut(duration: 0.12)) {
				menu_case.fast_scroll_letter = nil
			}
		}
	}

	private func leading_initial(for title: String) -> String
	{
		let trimmed = title.trimmingCharacters(
			in: .whitespacesAndNewlines)
		guard let first = trimmed.first else {
			return "#"
		}
		return String(first).uppercased()
	}
}

// MARK: - 工具方法
extension Comparable {
	func clamped(to limits: ClosedRange<Self>) -> Self
	{
		return min(max(self, limits.lowerBound), limits.upperBound)
	}
}

#Preview {
	let vm = MusicPlayerViewModel()
	let menu_case = MenuCase()

	ContentView()
		.environmentObject(vm)
		.environmentObject(menu_case)
}
