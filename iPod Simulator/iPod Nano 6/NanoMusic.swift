import SwiftUI

struct NanoRow: View {
	let title: String
	var subtitle: String?
	var icon: String?
	var song: Song?
	var value: String?
	let action: () -> Void

	var body: some View {
		Button(action: action) {
			HStack(spacing: 9) {
				if let song {
					TrackArtwork(song: song, size: 34)
						.clipShape(
							RoundedRectangle(
								cornerRadius: 4)
						)
				}
				if let icon {
					Image(systemName: icon).foregroundStyle(
						.cyan
					).frame(width: 22)
				}
				VStack(alignment: .leading, spacing: 2) {
					Text(title).font(
						.system(
							size: 16,
							weight: .medium))
					if let subtitle {
						Text(subtitle).font(
							.system(size: 12)
						).foregroundStyle(.secondary)
					}
				}
				.lineLimit(1)
				Spacer(minLength: 4)
				if let value {
					Text(value).font(.system(size: 14))
						.foregroundStyle(.cyan)
				} else {
					Image(systemName: "chevron.right").font(
						.caption
					).foregroundStyle(.secondary)
				}
			}
			.frame(minHeight: 44)
			.padding(.horizontal, 12)
			.contentShape(Rectangle())
			.overlay(alignment: .bottom) {
				Divider().padding(.leading, 10)
			}
		}
		.buttonStyle(.plain)
	}
}

struct NanoEmpty: View {
	@EnvironmentObject private var vm: MusicPlayerViewModel
	var message = "暂无内容"
	var icon = "music.note.list"
	var isMedia = false

	var body: some View {
		VStack(spacing: 11) {
			if !isMedia
				&& (vm.libraryState == .loading || vm.preparing) {
				ProgressView()
			} else {
				Image(systemName: icon).font(.title)
					.foregroundStyle(.secondary)
			}
			if !isMedia && vm.libraryState != .ready {
				Text(vm.libraryState.message)
				if case .failed = vm.libraryState {
					Button("重试", action: vm.retry)
				}
			} else {
				Text(message)
			}
			Text("可在 Classic 的设置中导入媒体").font(.caption)
				.foregroundStyle(
					.secondary)
		}
		.font(.subheadline)
		.frame(maxWidth: .infinity, maxHeight: .infinity)
	}
}

struct NanoMusic: View {
	@EnvironmentObject private var vm: MusicPlayerViewModel
	@EnvironmentObject private var nano: NanoState
	var body: some View {
		ScrollView {
			LazyVStack(spacing: 0) {
				NanoRow(
					title: "所有歌曲", icon: "music.note.list",
					value: "\(vm.songs.count)"
				) {
					nano.open(.songs(vm.allTracks))
				}.accessibilityIdentifier("nano.songs")
				ForEach(MusicCategory.allCases, id: \.self) {
					category in
					NanoRow(
						title: category.rawValue,
						value:
							"\(vm.groups(category).count)"
					) {
						nano.open(.groups(category))
					}
				}
			}
		}
	}
}

struct NanoGroups: View {
	@EnvironmentObject private var vm: MusicPlayerViewModel
	@EnvironmentObject private var nano: NanoState
	let category: MusicCategory
	var body: some View {
		let lists = vm.groups(category)
		if lists.isEmpty {
			NanoEmpty(message: "暂无" + category.rawValue)
		} else {
			ScrollView {
				LazyVStack(spacing: 0) {
					ForEach(lists) { group in
						NanoRow(
							title: group.name,
							value:
								"\(group.indices.count)"
						) {
							nano.open(.songs(group))
						}.accessibilityIdentifier(
							"nano.group.\(group.name)"
						)
					}
				}
			}
		}
	}
}

struct NanoTracks: View {
	@EnvironmentObject private var vm: MusicPlayerViewModel
	@EnvironmentObject private var nano: NanoState
	let group: TrackGroup
	var body: some View {
		if group.indices.isEmpty {
			NanoEmpty()
		} else {
			VStack(spacing: 0) {
				if let error = vm.playbackError {
					Text(error).font(.caption)
						.foregroundStyle(.orange)
						.lineLimit(2).padding(5)
				}
				ScrollViewReader { proxy in
					ScrollView {
						LazyVStack(spacing: 0) {
							ForEach(
								group.indices
									.indices,
								id: \.self
							) { position in
								let index =
									group
									.indices[
										position
									]
								if vm.songs
									.indices
									.contains(
										index
									) {
									let song =
										vm
										.songs[
											index
										]
									NanoRow(
										title:
											song
											.name,
										subtitle:
											song
											.artist,
										song:
											song,
										value:
											vm
											.current_song_index
											== index
											&& vm
												.is_playing
											? "▶"
											: nil
									) {
										nano
											.musicRow =
											position
										if vm
											.play(
												group,
												position:
													position
											) {
											nano
												.open(
													.app(
														.playing
													)
												)
										}
									}
									.id(
										position
									)
									.accessibilityIdentifier(
										"nano.track.\(position)"
									)
								}
							}
						}
					}
					.onAppear {
						if let row = nano.musicRow {
							proxy.scrollTo(
								row,
								anchor: .center)
						}
					}
				}
			}
		}
	}
}

struct NanoPlaying: View {
	@EnvironmentObject private var vm: MusicPlayerViewModel
	var body: some View {
		if vm.preparing {
			ProgressView("准备播放…")
		} else if let song = vm.current_song {
			VStack(spacing: 6) {
				HStack(spacing: 13) {
					TrackArtwork(song: song, size: 76)
						.clipShape(
							RoundedRectangle(
								cornerRadius: 5)
						)
					VStack(alignment: .leading, spacing: 3)
					{
						MarqueeText(text: song.name).id(
							song.id
						)
						.accessibilityElement(
							children: .ignore
						).accessibilityLabel(song.name)
						.accessibilityIdentifier(
							"nano.track.title")
						Text(song.artist).font(
							.system(size: 13))
						Text(song.album).font(
							.system(size: 12)
						).foregroundStyle(.secondary)
					}.lineLimit(1)
				}
				.frame(height: 83)
				if let error = vm.playbackError {
					Text(error).font(.caption).lineLimit(1)
						.foregroundStyle(.orange)
				}
				HStack(spacing: 5) {
					Text(playbackTime(vm.current_time))
						.accessibilityIdentifier(
							"nano.elapsed")
					Slider(
						value: Binding(
							get: {
								vm.current_time
							},
							set: { vm.seek(to: $0) }
						),
						in: 0 ... max(0.01, vm.duration)
					)
					.accessibilityLabel("播放进度")
					Text(playbackTime(vm.duration))
				}.font(.system(size: 10).monospacedDigit())
				HStack(spacing: 18) {
					control(
						"backward.end.fill", "上一首",
						vm.previous_song)
					control(
						vm.is_playing
							? "pause.fill"
							: "play.fill",
						vm.is_playing ? "暂停" : "播放",
						vm.play_pause)
					control(
						"forward.end.fill", "下一首",
						vm.next_song)
				}
				if vm.source == .appleMusic {
					SystemMusicVolume()
				} else {
					HStack {
						Image(
							systemName:
								"speaker.fill")
						Slider(
							value: Binding(
								get: {
									vm
										.current_volume
								},
								set: {
									vm
										.setVolume(
											$0
										)
								}),
							in: 0 ... vm.volumeLimit
						)
						.accessibilityLabel("音量")
						Image(
							systemName:
								"speaker.wave.3.fill"
						)
					}.font(.caption)
				}
			}.padding(.horizontal, 15)
		} else {
			NanoEmpty()
		}
	}

	private func control(
		_ icon: String, _ label: String, _ action: @escaping () -> Void
	) -> some View
	{
		Button(action: action) {
			Image(systemName: icon).font(
				.system(size: 23, weight: .medium)
			)
			.frame(width: 51, height: 46)
			.background(.white.opacity(0.09), in: Circle())
		}.buttonStyle(.plain).accessibilityLabel(label)
			.accessibilityIdentifier("nano." + icon)
	}
}

struct NanoGenius: View {
	@EnvironmentObject private var vm: MusicPlayerViewModel
	@EnvironmentObject private var nano: NanoState
	var body: some View {
		let groups = vm.groups(nano.geniusCategory).filter { group in
			group.indices.contains {
				vm.songs.indices.contains($0)
					&& vm.songs[$0].canMix
			}
		}
		VStack(spacing: 5) {
			Text("模拟混曲 · 当前曲库").font(.caption).foregroundStyle(
				.secondary)
			Picker("分组", selection: $nano.geniusCategory) {
				ForEach(
					[
						MusicCategory.artists, .albums,
						.genres
					], id: \.self
				) { choice in
					Text(choice.rawValue).tag(choice)
				}
			}.pickerStyle(.segmented).padding(.horizontal, 8)
			if let error = vm.playbackError {
				Text(error).font(.caption).lineLimit(2)
					.foregroundStyle(.orange)
			}
			if groups.isEmpty {
				NanoEmpty(message: "没有可混曲的歌曲")
			} else {
				ScrollView {
					LazyVStack(spacing: 0) {
						ForEach(groups) { group in
							NanoRow(
								title: group
									.name,
								icon: "shuffle"
							) {
								nano.mix(
									group,
									player:
										vm
								)
							}
							.accessibilityIdentifier(
								"nano.mix.\(group.name)"
							)
						}
					}
				}
			}
		}.padding(.top, 6)
	}
}

struct NanoSettings: View {
	@EnvironmentObject private var vm: MusicPlayerViewModel
	@EnvironmentObject private var settings: AppPreferences
	var body: some View {
		ScrollView {
			VStack(spacing: 0) {
				NanoRow(
					title: "随机播放",
					value: vm.shuffleEnabled ? "开启" : "关闭"
				) { vm.shuffleEnabled.toggle() }
				.accessibilityIdentifier(
					"nano.settings.shuffle"
				)
				.accessibilityValue(
					vm.shuffleEnabled ? "开启" : "关闭")
				NanoRow(
					title: "重复",
					value: vm.repeatMode.rawValue
				) { vm.repeatMode = vm.repeatMode.next }
				NanoRow(
					title: "提示音",
					value: settings.sounds ? "开启" : "关闭"
				) { settings.sounds.toggle() }
				NanoRow(
					title: "触感",
					value: settings.haptics ? "开启" : "关闭"
				) { settings.haptics.toggle() }
				NanoRow(
					title: "机身颜色",
					value: settings.finish.rawValue
				) {
					let finishes = ShellFinish.allCases
					settings.finish =
						finishes[
							((finishes.firstIndex(
								of: settings
									.finish)
								?? 0) + 1)
								% finishes.count
						]
				}
				.accessibilityIdentifier("nano.settings.finish")
				.accessibilityValue(settings.finish.rawValue)
				Text("iPod Nano · \(vm.source.rawValue)")
					.font(.caption).foregroundStyle(
						.secondary
					).padding(10)
			}
		}
	}
}

struct NanoPhotos: View {
	@EnvironmentObject private var vm: MusicPlayerViewModel
	@EnvironmentObject private var nano: NanoState
	var body: some View {
		if vm.pictures.isEmpty && vm.loadingPhotos {
			ProgressView()
		} else if vm.pictures.isEmpty {
			NanoEmpty(
				message: vm.photoAccess == .denied
					? "照片访问已拒绝" : "暂无照片", icon: "photo",
				isMedia: true)
		} else {
			ScrollViewReader { proxy in
				ScrollView {
					LazyVGrid(
						columns: Array(
							repeating: GridItem(
								.fixed(69),
								spacing: 3),
							count: 4), spacing: 3
					) {
						ForEach(
							vm.pictures.indices,
							id: \.self
						) { index in
							Button {
								nano.showPhoto(
									index,
									count:
										vm
										.pictures
										.count
								)
							} label: {
								MediaThumbnail(
									resource:
										vm
										.pictures[
											index
										]
								)
								.frame(
									width:
										69,
									height:
										69
								)
								.overlay(
									Rectangle()
										.strokeBorder(
											index
												== nano
												.photo
												? Color
													.cyan
												: .clear,
											lineWidth:
												2
										)
								)
							}
							.buttonStyle(.plain)
							.id(index)
							.accessibilityAddTraits(
								index
									== nano
									.photo
									? .isSelected
									: []
							)
							.accessibilityIdentifier(
								"nano.photo.\(index)"
							)
						}
					}.padding(.top, 3)
				}
				.onAppear {
					proxy.scrollTo(
						nano.photo, anchor: .center)
				}
			}
		}
	}
}

struct NanoPhotoViewer: View {
	@EnvironmentObject private var vm: MusicPlayerViewModel
	@EnvironmentObject private var nano: NanoState
	var body: some View {
		TabView(selection: $nano.photo) {
			ForEach(vm.pictures.indices, id: \.self) { index in
				MediaThumbnail(
					resource: vm.pictures[index],
					fullSize: true
				).tag(index)
			}
		}
		.tabViewStyle(.page(indexDisplayMode: .never))
		.accessibilityIdentifier("nano.viewer")
		.overlay(alignment: .bottom) {
			Text("\(nano.photo + 1) / \(vm.pictures.count)").font(
				.caption
			)
			.padding(5).background(
				.black.opacity(0.5), in: Capsule()
			).padding(5)
			.accessibilityIdentifier("nano.photo.position")
		}
	}
}
