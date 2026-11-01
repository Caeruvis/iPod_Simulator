//
//  Allsongs.swift
//  iPod Simulator
//
//  Created by 杨哲仁 on 2025/9/9.
//

import SwiftUI

struct Allsongs: View {
	@EnvironmentObject var vm: MusicPlayerViewModel
	@EnvironmentObject var serial: Index
	@EnvironmentObject var menu_case: MenuCase
	@EnvironmentObject var menu_controller: MenuController

	var body: some View {
		ScrollViewReader { proxy in
			ScrollView {
				LazyVStack(alignment: .leading, spacing: 0) {
					ForEach(
						Array(vm.songs.enumerated()),
						id: \.offset
					) { index, song in
						SongRowView(
							song: song,
							is_selected: index
								== serial
								.selected_index
						) {
							serial.selected_index =
								index
						}
						.id(index)
					}
				}
			}
			.scrollIndicators(.hidden)
			.onChange(of: serial.selected_index) {
				_, selected_index in
				withAnimation(.linear(duration: 0.1)) {
					proxy.scrollTo(
						selected_index, anchor: .center)
				}
			}
		}
		.onAppear {
			serial.selected_index = 0

			menu_controller.on_tap_action = { selected_index in
				guard vm.songs.indices.contains(selected_index)
				else {
					return
				}
				vm.play_song(at: selected_index)
				menu_case.navigate(to: .now_playing)
			}
		}
		.frame(width: 288, height: 192)
	}
}

struct SongRowView: View {
	@EnvironmentObject var vm: MusicPlayerViewModel

	let song: Song
	let is_selected: Bool
	let on_tap: () -> Void

	var body: some View {
		HStack(alignment: .top) {
			if let cover = song.artwork {
				Image(uiImage: cover)
					.resizable()
					.scaledToFill()
					.frame(width: 40, height: 40)
					.clipped()
			} else {
				Rectangle()
					.fill(Color.gray)
					.frame(width: 40, height: 40)
			}

			VStack(alignment: .leading, spacing: 4) {
				Text(song.name)
					.font(.body)
					.foregroundColor(
						is_selected ? .white : .black
					)
					.lineLimit(1)
					.truncationMode(.tail)
				Text("\(song.artist) - \(song.album)")
					.font(.caption)
					.foregroundColor(
						is_selected ? .white : .black
					)
					.lineLimit(1)
					.truncationMode(.tail)
			}

			Spacer()

			if is_selected {
				Image(systemName: "chevron.right")
					.foregroundColor(.white)
			}
		}
		.padding(.horizontal)
		.frame(height: 48)
		.background(
			is_selected
				? AnyView(
					LinearGradient(
						colors: [.skyblue, .blue],
						startPoint: .top,
						endPoint: .bottom))
				: AnyView(Color.white))
	}
}
