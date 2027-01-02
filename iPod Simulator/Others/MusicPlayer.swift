//
//  MusicPlayer.swift
//  iPod Simulator
//
//  Created by 杨哲仁 on 2025/7/6.
//

import SwiftUI

struct MusicPlayerView: View {
	@EnvironmentObject var vm: MusicPlayerViewModel
	var body: some View {
		VStack(spacing: 20) {
			if vm.songs.isEmpty {
				Text(vm.libraryState.message)
				if case .failed = vm.libraryState {
					Button("重试", action: vm.retry)
				}
			} else {
				TrackArtwork(song: vm.current_song, size: 228)
					.cornerRadius(12)
					.shadow(radius: 5)

				Text((vm.current_song?.name ?? "暂无歌曲"))
					.iPodTextStyle(.title2).bold()
				Text((vm.current_song?.artist ?? ""))
					.foregroundColor(
						.gray)

				Slider(
					value: Binding(
						get: {
							vm.current_time
						},
						set: { new_val in
							vm.seek(to: new_val)
						}),
					in: 0 ... max(0.01, vm.duration))

				HStack {
					Text(playbackTime(vm.current_time))
					Spacer()
					Text(playbackTime(vm.duration))
				}
				.iPodTextStyle(.caption1)
				.padding(.horizontal)

				HStack(spacing: 30) {
					Button(action: {
						vm.playback_mode.toggle()
					}) {
						Image(
							systemName: vm
								.playback_mode
								.icon_name
						)
						.font(.title2)
					}

					Button(action: vm.previous_song) {
						Image(
							systemName:
								"backward.fill"
						).font(.title)
					}

					Button(action: vm.play_pause) {
						Image(
							systemName: vm
								.is_playing
								? "pause.fill"
								: "play.fill"
						)
						.font(.system(size: 50))
					}

					Button(action: vm.next_song) {
						Image(
							systemName:
								"forward.fill"
						).font(.title)
					}

					Button(action: {
						vm.show_playlist.toggle()
					}) {
						Image(systemName: "list.bullet")
							.font(.title2)
					}
				}
				.padding(.top)

				if vm.source == .appleMusic {
					SystemMusicVolume()
				} else {
					Slider(
						value: Binding(
							get: {
								vm
									.current_volume
							},
							set: {
								vm.setVolume($0)
							}),
						in: 0 ... vm.volumeLimit
					)
					.accessibilityLabel("音量")
				}
			}
		}
		.iPodTextStyle(.body)
		.sheet(isPresented: $vm.show_playlist) {
			PlaylistView(vm: vm)
		}
		.frame(
			maxWidth: 400,
			maxHeight: 600
		)
		.padding()
	}
}

struct PlaylistView: View {
	@ObservedObject var vm: MusicPlayerViewModel

	var body: some View {
		ZStack {
			VStack {
				GroupBox(label: Text("当前播放")) {
					HStack {
						TrackArtwork(
							song: vm.current_song,
							size: 60
						).cornerRadius(8)
						VStack(alignment: .leading) {
							Text(
								(vm
									.current_song?
									.name
									?? "暂无歌曲")
							).bold()
							Text(
								(vm
									.current_song?
									.artist
									?? "")
									+ " - "
									+ (vm
										.current_song?
										.album
										?? "")
							)
							.iPodTextStyle(
								.caption1
							)
							.foregroundColor(.gray)
						}
					}
				}
				.cornerRadius(25)

				List(vm.songs) { song in
					HStack {
						TrackArtwork(
							song: song, size: 50
						).cornerRadius(6)
						VStack(alignment: .leading) {
							Text(song.name)
								.iPodTextStyle(
									.headline
								)
							Text(
								song.artist
									+ " - "
									+ song
									.album
							)
							.iPodTextStyle(
								.caption1
							)
							.foregroundColor(.gray)
						}
					}
					.onTapGesture {
						if let index = vm.songs
							.firstIndex(where: {
								$0.id == song.id
							}) {
							vm.play_song(at: index)
						}
					}
				}
				.cornerRadius(25)
			}
			.padding()
		}
		.iPodTextStyle(.body)
	}
}

#Preview {
	MusicPlayerView().environmentObject(MusicPlayerViewModel())
}
