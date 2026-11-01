//
//  CoverFlowEffect.swift
//  iPod Simulator
//
//  Created by 杨哲仁 on 2025/7/3.
//

import SwiftUI

struct CoverFlowEffect: View {
	@Environment(\.accessibilityReduceMotion) private var reduce_motion
	@EnvironmentObject var menu_case: MenuCase
	@EnvironmentObject var vm: MusicPlayerViewModel
	@EnvironmentObject var menu_controller: MenuController

	// Apple 未公开几何参数；这些值按 288 × 192 屏幕比例保留为可调估计值。
	private let cover_size: CGFloat = 96
	private let open_card_width: CGFloat = 214
	private let open_card_height: CGFloat = 150

	private var selected_album_index: Int {
		guard !vm.albums.isEmpty else {
			return 0
		}
		return menu_case.selected_index.clamped(
			to: 0 ... vm.albums.count - 1)
	}

	private var browse_animation: Animation {
		reduce_motion
			? .linear(duration: 0.01) : ClassicMotion.cover_browse
	}

	private var open_animation: Animation {
		reduce_motion
			? .linear(duration: 0.01) : ClassicMotion.cover_open
	}

	var body: some View {
		ZStack {
			Color.white

			if vm.albums.isEmpty {
				VStack(spacing: 7) {
					Image(systemName: "music.note")
						.font(
							.system(
								size: 32,
								weight: .light))
					Text("没有可显示的专辑")
						.font(
							.custom(
								"MyriadPro-Regular",
								size: 12))
				}
				.foregroundStyle(.gray)
			} else {
				ForEach(
					Array(vm.albums.enumerated()),
					id: \.element.id
				) { index, album in
					album_card(album, at: index)
				}
			}
		}
		.frame(width: 288, height: 192)
		.clipped()
		.onAppear(perform: install_tap_action)
		.onChange(of: vm.albums.count) { _, album_count in
			guard album_count > 0 else {
				menu_case.selected_index = 0
				menu_case.is_cover_flow_album_open = false
				return
			}
			menu_case.selected_index = menu_case.selected_index
				.clamped(to: 0 ... album_count - 1)
		}
	}

	@ViewBuilder
	private func album_card(_ album: AlbumGroup, at index: Int) -> some View
	{
		let relative_index = index - selected_album_index
		let distance = abs(relative_index)
		let is_selected = relative_index == 0
		let is_open = is_selected && menu_case.is_cover_flow_album_open
		let side_rotation = relative_index < 0 ? 58.0 : -58.0
		let rotation =
			is_open ? 180.0 : (is_selected ? 0.0 : side_rotation)

		ZStack {
			album_front(album, is_selected: is_selected)
				.opacity(is_open ? 0 : 1)

			album_back(album)
				.rotation3DEffect(
					.degrees(180), axis: (x: 0, y: 1, z: 0)
				)
				.opacity(is_open ? 1 : 0)
		}
		.frame(
			width: is_open ? open_card_width : cover_size,
			height: is_open ? open_card_height : 158
		)
		.rotation3DEffect(
			.degrees(rotation),
			axis: (x: 0, y: 1, z: 0),
			perspective: 0.58
		)
		.scaleEffect(is_open ? 1 : (is_selected ? 1.08 : 0.9))
		.offset(
			x: menu_case.is_cover_flow_album_open && !is_selected
				? (relative_index < 0 ? -190 : 190)
				: horizontal_offset(for: relative_index),
			y: is_open ? 0 : -3
		)
		.opacity(
			menu_case.is_cover_flow_album_open && !is_selected
				? 0 : 1
		)
		.zIndex(is_open ? 1_000 : Double(vm.albums.count - distance))
		.animation(
			open_animation,
			value: menu_case.is_cover_flow_album_open
		)
		.animation(browse_animation, value: menu_case.selected_index)
	}

	private func horizontal_offset(for relative_index: Int) -> CGFloat
	{
		guard relative_index != 0 else {
			return 0
		}
		let direction: CGFloat = relative_index < 0 ? -1 : 1
		let queue_spacing =
			CGFloat(max(abs(relative_index) - 1, 0)) * 23
		return direction * (66 + queue_spacing)
	}

	private func album_front(_ album: AlbumGroup, is_selected: Bool)
		-> some View
	{
		VStack(spacing: 0) {
			artwork_view(album.artwork)
				.frame(width: cover_size, height: cover_size)
				.overlay {
					Rectangle()
						.stroke(
							Color.black.opacity(
								0.14),
							lineWidth: 0.6)
				}
				.shadow(
					color: .black.opacity(0.42), radius: 3,
					y: 2)

			artwork_view(album.artwork)
				.frame(width: cover_size, height: cover_size)
				.scaleEffect(x: 1, y: -1)
				.mask {
					LinearGradient(
						colors: [
							.white.opacity(0.3),
							.clear
						],
						startPoint: .top,
						endPoint: .bottom
					)
				}
				.frame(height: 22, alignment: .top)
				.clipped()

			VStack(spacing: 0) {
				Text(album.name)
					.foregroundStyle(.black)
				Text(album.artist)
					.foregroundStyle(.gray)
			}
			.font(.custom("MyriadPro-Regular", size: 10.5))
			.lineLimit(1)
			.truncationMode(.tail)
			.frame(width: 178)
			.opacity(is_selected ? 1 : 0)
		}
		.frame(width: cover_size, height: 158, alignment: .top)
	}

	private func album_back(_ album: AlbumGroup) -> some View
	{
		VStack(spacing: 0) {
			VStack(spacing: 0) {
				Text(album.name)
					.font(
						.custom(
							"MyriadPro-Regular",
							size: 13)
					)
					.fontWeight(.semibold)
					.foregroundStyle(.black)
					.lineLimit(1)
				Text(album.artist)
					.font(
						.custom(
							"MyriadPro-Regular",
							size: 10)
					)
					.foregroundStyle(.gray)
					.lineLimit(1)
			}
			.padding(.horizontal, 8)
			.frame(height: 34)
			.frame(maxWidth: .infinity)
			.background(
				LinearGradient(
					colors: [.white, Color(white: 0.83)],
					startPoint: .top,
					endPoint: .bottom
				)
			)

			ScrollViewReader { proxy in
				ScrollView {
					LazyVStack(spacing: 0) {
						ForEach(
							Array(
								album
									.song_indices
									.enumerated()
							), id: \.offset
						) { list_index, song_index in
							song_row(
								vm.songs[
									song_index
								],
								number:
									list_index
									+ 1,
								is_selected:
									list_index
									== menu_case
									.cover_flow_song_index
							)
							.id(list_index)
						}
					}
				}
				.scrollIndicators(.hidden)
				.onChange(of: menu_case.cover_flow_song_index) {
					_, new_index in
					withAnimation(.linear(duration: 0.1)) {
						proxy.scrollTo(
							new_index,
							anchor: .center)
					}
				}
			}
		}
		.frame(width: open_card_width, height: open_card_height)
		.background(Color.white)
		.clipShape(RoundedRectangle(cornerRadius: 3))
		.overlay {
			RoundedRectangle(cornerRadius: 3)
				.stroke(
					Color.black.opacity(0.3), lineWidth: 0.8
				)
		}
		.shadow(color: .black.opacity(0.45), radius: 6, y: 3)
	}

	private func song_row(_ song: Song, number: Int, is_selected: Bool)
		-> some View
	{
		HStack(spacing: 5) {
			Text("\(number)")
				.frame(width: 14, alignment: .trailing)
				.foregroundStyle(is_selected ? .white : .gray)

			Text(song.name)
				.lineLimit(1)
				.truncationMode(.tail)

			Spacer(minLength: 3)

			if is_selected {
				Image(systemName: "play.fill")
					.font(.system(size: 7))
			}
		}
		.font(.custom("MyriadPro-Regular", size: 10.5))
		.foregroundStyle(is_selected ? .white : .black)
		.padding(.horizontal, 6)
		.frame(height: 23)
		.background {
			if is_selected {
				LinearGradient(
					colors: [.skyblue, .blue],
					startPoint: .top,
					endPoint: .bottom
				)
			}
		}
	}

	@ViewBuilder
	private func artwork_view(_ artwork: UIImage?) -> some View
	{
		if let artwork {
			Image(uiImage: artwork)
				.resizable()
				.scaledToFill()
				.clipped()
		} else {
			ZStack {
				LinearGradient(
					colors: [
						Color(white: 0.86),
						Color(white: 0.58)
					],
					startPoint: .top,
					endPoint: .bottom
				)
				Image(systemName: "music.note")
					.font(.system(size: 30, weight: .light))
					.foregroundStyle(Color(white: 0.32))
			}
		}
	}

	private func install_tap_action()
	{
		menu_controller.on_tap_action = { _ in
			guard vm.albums.indices.contains(selected_album_index)
			else {
				return
			}
			let album = vm.albums[selected_album_index]

			if menu_case.is_cover_flow_album_open {
				let list_index = menu_case.cover_flow_song_index
					.clamped(
						to: 0 ... album.song_indices
							.count - 1)
				vm.play_song(at: album.song_indices[list_index])
				menu_case.navigate(to: .now_playing)
			} else {
				menu_case.cover_flow_song_index = 0
				withAnimation(open_animation) {
					menu_case.is_cover_flow_album_open =
						true
				}
			}
		}
	}
}

#Preview {
	let serial = Index()
	let menu_case = MenuCase()
	let menu_controller = MenuController(
		serial: serial, menu_case: menu_case)

	CoverFlowEffect()
		.environmentObject(MusicPlayerViewModel())
		.environmentObject(menu_case)
		.environmentObject(menu_controller)
}
