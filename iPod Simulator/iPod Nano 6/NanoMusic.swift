import SwiftUI

struct NanoRow: View {
	let title: String
	var subtitle: String?
	var icon: String?
	var song: Song?
	var value: String?
	var toggle: Bool?
	var track = false
	var speaker = false
	var inset: CGFloat = 10
	let action: () -> Void

	var body: some View {
		Button(action: action) {
			HStack(spacing: 9) {
				if let song {
					TrackArtwork(song: song, size: 66)
				}
				if let icon {
					Image(systemName: icon).font(
						.system(size: 25)
					)
					.foregroundStyle(.secondary).frame(
						width: 32)
				}
				VStack(alignment: .leading, spacing: 2) {
					if let subtitle {
						NanoListName(text: title).font(
							.system(
								size: 23,
								weight: .bold))
						NanoListName(text: subtitle)
							.font(.system(size: 20))
							.foregroundStyle(
								.secondary)
					} else {
						Text(title).font(
							.system(
								size: 23,
								weight: .bold))
					}
				}.lineLimit(1)
				Spacer(minLength: 3)
				if let toggle {
					NanoSwitch(enabled: toggle)
				} else if let value {
					Text(value).font(
						.system(
							size: 19,
							weight: .semibold)
					)
					.foregroundStyle(
						Color(
							red: 0.22, green: 0.37,
							blue: 0.56))
				} else if speaker {
					Image(systemName: "speaker.wave.2.fill")
						.font(.system(size: 18))
				} else if !track {
					Image(systemName: "chevron.right").font(
						.system(
							size: 16, weight: .heavy
						)
					)
					.foregroundStyle(.secondary)
				}
			}
			.padding(.leading, song == nil ? 12 : 0)
			.padding(.trailing, inset)
			.frame(height: 69)
			.contentShape(Rectangle())
			.overlay(alignment: .bottom) {
				Color(white: 0.82).frame(height: 1)
			}
		}
		.buttonStyle(NanoSelection())
	}
}

/// A left swipe on a clipped name reveals its end without selecting the song.
private struct NanoListName: View {
	let text: String
	@Environment(\.accessibilityReduceMotion) private var reduceMotion
	@State private var overflow: CGFloat = 0
	@State private var reading = false
	@State private var distance: CGFloat = 0

	var body: some View {
		Text(text).lineLimit(1).opacity(reading ? 0 : 1)
			.overlay(alignment: .leading) {
				GeometryReader { size in
				  let available = size.size.width
				  Text(text).fixedSize()
				    .onGeometryChange(for: CGFloat.self) {
				      max(0, $0.size.width - available)
				    } action: {
				      overflow = $0
				    }
				    .offset(x: -distance)
				    .opacity(reading ? 1 : 0)
				}
				.clipped().allowsHitTesting(false)
				.accessibilityHidden(true)
			}
			.contentShape(Rectangle())
			.simultaneousGesture(
				DragGesture(minimumDistance: 16).onEnded {
					event in
					let delta = event.translation
					if delta.width < -max(
						24, abs(delta.height) * 1.2) {
						reading = true
					}
				}, isEnabled: overflow > 1
			)
			.task(id: reading) {
				guard reading else {
					return
				}
				let duration =
					reduceMotion
					? 0 : min(8, max(0.45, overflow / 74))
				withAnimation(
					reduceMotion
						? nil
						: .linear(duration: duration)
				) { distance = overflow }
				defer {
					distance = 0
					reading = false
				}
				try? await Task.sleep(
					for: .seconds(duration + 1.4))
			}
	}
}

// A standard Button also fires after dragging horizontally inside its row.
private struct NanoSelection: PrimitiveButtonStyle {
	@Environment(\.isEnabled) private var enabled
	@State private var selected = false

	func makeBody(configuration: Configuration) -> some View
	{
		let pressed = enabled && selected
		configuration.label
			.foregroundStyle(pressed ? Color.white : Color.black)
			.background {
				if pressed {
					LinearGradient(
						colors: [
							Color(
								red: 0.35,
								green: 0.71,
								blue: 1), .blue
						],
						startPoint: .top,
						endPoint: .bottom)
				}
			}
			.onTapGesture {
				guard enabled else {
					return
				}
				selected = true
				configuration.trigger()
			}
			.task(id: selected) {
				guard selected else {
					return
				}
				try? await Task.sleep(for: .milliseconds(130))
				selected = false
			}
			.accessibilityElement(children: .combine)
			.accessibilityAddTraits(.isButton)
			.accessibilityAction {
				if enabled {
					configuration.trigger()
				}
			}
	}
}

private struct NanoSwitch: View {
	let enabled: Bool
	var body: some View {
		HStack(spacing: 0) {
			if !enabled {
				handle
			}
			Text(enabled ? "ON" : "OFF").font(
				.system(size: 15, weight: .bold)
			)
			.foregroundStyle(enabled ? .white : .gray).frame(
				width: 42)
			if enabled {
				handle
			}
		}
		.background(
			enabled ? Color.blue.gradient : Color.white.gradient
		)
		.clipShape(RoundedRectangle(cornerRadius: 4))
		.overlay(
			RoundedRectangle(cornerRadius: 4).strokeBorder(
				.black.opacity(0.32))
		)
		.accessibilityHidden(true)
	}
	private var handle: some View {
		NanoSilverBar().frame(width: 22, height: 36)
			.overlay(Rectangle().strokeBorder(.black.opacity(0.2)))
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
				.foregroundStyle(.secondary)
		}
		.font(.body)
		.frame(maxWidth: .infinity, maxHeight: .infinity)
		.contentShape(Rectangle()).nanoHomeHold()
	}
}

struct NanoMusic: View {
	@EnvironmentObject private var vm: MusicPlayerViewModel
	@EnvironmentObject private var nano: NanoState
	var body: some View {
		ScrollView {
			VStack(spacing: 0) {
				NanoRow(title: "Genius 混曲", icon: "atom") {
					nano.open(.app(.genius))
				}.id("nano.top")
				category(.playlists, "music.note.list")
				category(.artists, "music.mic")
				category(.albums, "square.stack.fill")
				NanoRow(title: "歌曲", icon: "music.note") {
					nano.open(
						.songs(NanoState.music(in: vm)))
				}.accessibilityIdentifier("nano.songs")
				category(.genres, "guitars.fill")
				category(.composers, "music.quarternote.3")
				category(.books, "book.fill")
				category(.podcasts, "mic.fill")
			}
		}
	}
	private func category(_ item: MusicCategory, _ icon: String)
		-> some View
	{
		NanoRow(
			title: item == .artists ? "表演者" : item.rawValue,
			icon: icon
		) {
			nano.open(.groups(item))
		}.accessibilityIdentifier(
			"nano.category.\(String(describing: item))")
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
					Color.clear.frame(height: 0).id(
						"nano.top")
					ForEach(lists) { group in
						item(group)
					}
				}
			}
		}
	}

	private func item(_ group: TrackGroup) -> some View
	{
		let first = group.indices.first.flatMap {
			vm.songs.indices.contains($0) ? vm.songs[$0] : nil
		}
		let art =
			category == .albums || category == .podcasts
			|| category == .books
		let count =
			category == .podcasts
			? "\(group.indices.count) 个节目"
			: "\(group.indices.count) 首"
		return NanoRow(
			title: group.name,
			subtitle: category == .albums ? first?.artist : count,
			icon: category == .playlists ? "music.note.list" : nil,
			song: art ? first : nil
		) {
			nano.open(.songs(group))
		}.accessibilityIdentifier("nano.group.\(group.name)")
	}
}

struct NanoTracks: View {
	@EnvironmentObject private var vm: MusicPlayerViewModel
	@EnvironmentObject private var nano: NanoState
	let group: TrackGroup
	var inspecting = false
	@State private var letters: [NanoSection] = []
	@GestureState private var index: Int?

	var body: some View {
		if group.indices.isEmpty {
			NanoEmpty()
		} else {
			VStack(spacing: 0) {
				if let error = vm.playbackError {
					Text(error).font(.caption)
						.foregroundStyle(.red)
						.lineLimit(2).padding(5)
				}
				ScrollViewReader { proxy in
					ScrollView {
						LazyVStack(spacing: 0) {
							Color.clear.frame(
								height: 0
							).id("nano.top")
							if group.id
								== "nano.songs" {
								shuffle
							}
							ForEach(
								group.indices
									.indices,
								id: \.self
							) { position in
								row(position)
									.id(
										position
									)
							}
						}
					}
					.scrollIndicators(
						letters.isEmpty
							? .automatic : .hidden
					)
					.overlay(alignment: .trailing) {
						if !letters.isEmpty {
							alphabet(proxy)
						}
					}
					.overlay(alignment: .leading) {
						if let index,
							letters.indices
								.contains(index) {
							Text(
								letters[index]
									.label
							).font(
								.system(
									size:
										78,
									weight:
										.bold
								)
							)
							.foregroundStyle(.white)
							.frame(
								width: 120,
								height: 120
							)
							.background(
								.black.opacity(
									0.42),
								in:
									RoundedRectangle(
										cornerRadius:
											16
									)
							)
							.padding(.leading, 12)
							.allowsHitTesting(false)
						}
					}
				}
			}
			.task(id: group.id) {
				if group.id == "nano.songs"
					&& group.indices.count >= 5 {
					letters = NanoSection.index(
						group, in: vm.songs)
				}
			}
		}
	}

	private var shuffle: some View {
		Button {
			let playable = group.indices.indices.filter {
				position in
				let i = group.indices[position]
				return vm.songs.indices.contains(i)
					&& vm.songs[i].canMix
			}
			guard let initial = playable.randomElement() else {
				return
			}
			let order = TrackGroup(
				id: "nano.shuffle", name: group.name,
				indices: playable.map { group.indices[$0] })
			if vm.play(
				order,
				position: playable.firstIndex(of: initial) ?? 0) {
				vm.shuffleEnabled = true
				nano.open(.app(.playing))
			}
		} label: {
			HStack {
				Text("随机播放").font(
					.system(size: 23, weight: .bold))
				Image(systemName: "shuffle").foregroundStyle(
					.secondary)
				Spacer()
			}
			.padding(.leading, 12).frame(height: 69).contentShape(
				Rectangle()
			)
			.overlay(alignment: .bottom) {
				Color(white: 0.82).frame(height: 1)
			}
		}.buttonStyle(NanoSelection()).accessibilityIdentifier(
			"nano.shuffleAll")
	}

	@ViewBuilder private func row(_ position: Int) -> some View
	{
		let i = group.indices[position]
		if vm.songs.indices.contains(i) {
			let song = vm.songs[i]
			let playing =
				vm.current_song_index == i && vm.hasSelection
			NanoRow(
				title: song.name, subtitle: song.artist,
				track: true, speaker: playing,
				inset: letters.isEmpty ? 10 : 26
			) {
				if vm.play(group, position: position) {
					if inspecting {
						nano.back()
					} else {
						nano.open(.app(.playing))
					}
				}
			}
			.accessibilityIdentifier("nano.track.\(position)")
			.accessibilityAddTraits(playing ? .isSelected : [])
		}
	}

	private func alphabet(_ proxy: ScrollViewProxy) -> some View
	{
		GeometryReader { geometry in
		  VStack(spacing: 2) {
		    ForEach(0..<17, id: \.self) { i in
		      if i > 0 { Spacer(minLength: 0) }
		      let side: CGFloat = i.isMultiple(of: 4) ? 5 : 3
		      Circle().frame(width: side, height: side)
		    }
		  }
		  .padding(.vertical, 7)
		  .foregroundStyle(.gray).frame(width: 26)
		  .contentShape(Rectangle())
		  .gesture(
		    DragGesture(minimumDistance: 0).updating($index) { value, state, _ in
		      let ratio = value.location.y / max(1, geometry.size.height)
		      state = NanoSection.position(at: ratio, count: letters.count)
		    }
		  )
		  .onChange(of: index) { _, selection in
		    if let selection, letters.indices.contains(selection) {
		      proxy.scrollTo(letters[selection].row, anchor: .top)
		    }
		  }
		}
		.frame(width: 26).accessibilityLabel("歌曲索引")
		.accessibilityIdentifier("nano.index")
	}
}
