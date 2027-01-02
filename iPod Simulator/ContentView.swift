import SwiftUI
import PhotosUI
import UniformTypeIdentifiers

struct ContentView: View {
	@EnvironmentObject private var vm: MusicPlayerViewModel
	@EnvironmentObject private var settings: AppPreferences
	@Environment(\.scenePhase) private var phase
	@StateObject private var classic = MenuCase()
	@StateObject private var nano = NanoState()
	@StateObject private var radio = RadioTuner()
	@StateObject private var log = FitnessLog()
	@StateObject private var memos = VoiceMemos()
	@StateObject private var shuffle = ShuffleController()
	@State private var showSettings = false

	var body: some View {
		ZStack(alignment: .trailing) {
			GeometryReader { available in
			  VStack {
			    HStack {
			      Spacer()
			      Button {
			        shuffle.clearTransient()
			        memos.stop()
			        radio.stop()
			        withAnimation(.easeInOut) { showSettings = true }
			      } label: {
			        Image(systemName: "gear")
			          .font(.title)
			          .padding()
			      }
			      .accessibilityLabel("设置")
			      .accessibilityIdentifier("app.settings")
			    }
			    Spacer()
			    fittedDevice(in: available.size)
			    Spacer()
			  }
			}
			.allowsHitTesting(!showSettings)
			.accessibilityHidden(showSettings)

			if showSettings {
				Color.black.opacity(0.3)
					.ignoresSafeArea()
					.onTapGesture { closeSettings() }
					.accessibilityLabel("关闭设置")
					.accessibilityIdentifier(
						"app.closeDrawer"
					)
					.transition(.opacity)
					.zIndex(1)

				SettingsView {
					settings.device = $0
					closeSettings()
				}
				.frame(width: 250)
				.frame(maxHeight: .infinity)
				.background(.dynamicBgdWhite)
				.transition(.move(edge: .trailing))
				.zIndex(2)
			}
		}
		.iPodTextStyle(.body)
		.environmentObject(classic)
		.environmentObject(nano)
		.environmentObject(radio)
		.environmentObject(log)
		.environmentObject(memos)
		.environmentObject(shuffle)
		.preferredColorScheme(settings.appearance.scheme)
		.onChange(of: settings.device) { vm.systemVolume.cancel() }
		.onChange(of: phase) { _, newPhase in
			if newPhase == .active {
				vm.checkAuthorization()
				vm.checkPhotoAccess()
			} else {
				vm.systemVolume.cancel()
				vm.savePosition()
			}
		}
		.onChange(of: classic.menu_state) { _, page in
			if page == .picture || page == .video {
				vm.openPhotos()
			}
		}
		.onChange(of: nano.current) { _, page in
			if page == .app(.photos) {
				vm.openPhotos()
			}
		}
		.onChange(of: vm.pictures) { previous, images in
			classic.mediaChanged(
				vm, previous: previous, page: .picture)
			nano.photosChanged(from: previous, to: images)
		}
		.onChange(of: vm.videos) { previous, _ in
			classic.mediaChanged(
				vm, previous: previous, page: .video)
		}
		.onChange(of: vm.playbackEntry) { _, id in
			classic.trackChanged(id)
		}
		.onChange(of: vm.libraryRevision) { _, _ in
			classic.libraryChanged(vm)
			nano.refreshLibrary()
		}
		.onChange(of: settings.voiceOver) { _, _ in
			shuffle.clearTransient()
		}
		.onChange(of: settings.sounds) { _, _ in
			shuffle.clearTransient()
		}
	}

	private func closeSettings()
	{
		withAnimation(.easeInOut) { showSettings = false }
	}

	// Keep the original point sizes. Only shrink when available space is too small.
	private func fittedDevice(in available: CGSize) -> some View
	{
		let size: CGSize
		switch settings.device {
		case .classic:
			size = iPodClassic.size
		case .shuffle:
			size = iPodShuffle.size
		case .nano:
			size = NanoGeometry.size
		}
		let horizontalMargin: CGFloat =
			settings.device == .classic ? 24 : 0
		let verticalMargin: CGFloat =
			settings.device == .shuffle ? 166 : 114
		let scale = max(
			0.1,
			min(
				1,
				(available.width - horizontalMargin)
					/ size.width,
				(available.height - verticalMargin)
					/ size.height))
		return
			device
			.frame(width: size.width, height: size.height)
			.scaleEffect(scale)
			.frame(
				width: size.width * scale,
				height: size.height * scale)
	}

	@ViewBuilder private var device: some View {
		switch settings.device {
		case .classic:
			iPodClassic()
		case .shuffle:
			iPodShuffle()
		case .nano:
			NanoInterface()
		}
	}
}

struct SettingsView: View {
	@EnvironmentObject private var settings: AppPreferences
	let select: (DeviceStyle) -> Void

	var body: some View {
		VStack(alignment: .leading) {
			Text("设置")
				.iPodTextStyle(.title1)
				.foregroundStyle(.dynamicTextBlack)
				.padding()
			Divider()

			VStack(alignment: .leading, spacing: 8) {
				Text("选择设备风格")
					.iPodTextStyle(.headline)
					.foregroundStyle(.dynamicTextBlack)
				ForEach(DeviceStyle.allCases) { device in
					let checked = settings.device == device
					Button {
						select(device)
					} label: {
						HStack {
							Image(
								systemName:
									checked
									? "largecircle.fill.circle"
									: "circle"
							)
							.foregroundColor(.blue)
							Text(
								device
									== .shuffle
									? "iPod Shuffle"
									: device
										.rawValue
							)
							.foregroundStyle(
								.dynamicTextBlack
							)
							Spacer()
						}
						.padding(.vertical, 4)
						.contentShape(Rectangle())
					}
					.buttonStyle(.plain)
					.accessibilityIdentifier(
						"device.\(String(describing: device))"
					)
					.accessibilityAddTraits(
						checked ? .isSelected : [])
				}
			}
			.padding()
			Spacer()
		}
		.accessibilityAction(.escape) { select(settings.device) }
	}
}

struct LibraryManager: View {
	@EnvironmentObject private var vm: MusicPlayerViewModel
	@Environment(\.dismiss) private var dismiss
	@State private var importing = false
	@State private var kind: MediaKind = .music
	@State private var importError: String?

	var body: some View {
		NavigationStack {
			Form {
				librarySection
				photoSection
			}
			.iPodTextStyle(.body)
			.navigationTitle("曲库与媒体")
			.navigationBarTitleDisplayMode(.inline)
			.toolbar {
				ToolbarItem(
					placement: .confirmationAction
				) {
					Button("完成") { dismiss() }
						.iPodTextStyle(.headline)
						.accessibilityIdentifier(
							"app.done")
				}
			}
			.fileImporter(
				isPresented: $importing,
				allowedContentTypes: types,
				allowsMultipleSelection: true
			) { result in
				switch result {
				case .success(let urls):
					Task {
						await vm.importFiles(
							urls, kind: kind
						)
					}
				case .failure(let error):
					importError =
						error
						.localizedDescription
				}
			}
		}
	}

	private var types: [UTType] {
		switch kind {
		case .photo:
			[.image]
		case .video:
			[.movie]
		default:
			[.audio]
		}
	}

	private var photoSection: some View {
		Section {
			LabeledContent(
				"照片访问权限", value: vm.photoAccess.photoTitle)
			if vm.loadingPhotos {
				ProgressView("读取中…")
			} else if vm.photoAccess == .notDetermined
				|| vm.photoAccess.permitsReading {
				Button(
					vm.photoAccess == .notDetermined
						? "允许访问系统照片" : "刷新照片与视频"
				) {
					vm.openPhotos(forceRefresh: true)
				}.accessibilityIdentifier("photos.request")
			}
			if vm.photoAccess == .limited {
				Button("管理已选照片和视频") {
					guard
						let scene = UIApplication.shared
							.connectedScenes
							.compactMap({
								$0
									as? UIWindowScene
							})
							.first(where: {
								$0
									.activationState
									== .foregroundActive
							}),
						var host = scene.keyWindow?
							.rootViewController
					else {
						return
					}
					while let next = host
						.presentedViewController {
						host = next
					}
					PHPhotoLibrary.shared()
						.presentLimitedLibraryPicker(
							from: host)
				}.accessibilityIdentifier("photos.manage")
			}
			if vm.photoAccess == .denied
				|| vm.photoAccess == .limited,
				let settings = URL(
					string: UIApplication
						.openSettingsURLString) {
				Link("更改照片访问权限", destination: settings)
			}
		} header: {
			Text("照片与视频").iPodTextStyle(.footnote)
		} footer: {
			Text("只显示允许访问的照片和视频。你也可以继续从文件导入。").iPodTextStyle(
				.footnote)
		}
	}

	private var librarySection: some View {
		Section {
			LabeledContent("当前来源", value: vm.source.rawValue)
			if vm.importing || vm.libraryState == .loading {
				ProgressView(vm.importing ? "导入中…" : "读取中…")
			} else {
				Text(
					vm.libraryState == .ready
						? "\(vm.songs.count) 首 · \(vm.albums.count) 张专辑 · \(vm.playlists.count) 个列表"
						: vm.libraryState.message
				)
				.iPodTextStyle(.footnote).foregroundStyle(
					.secondary)
			}
			LabeledContent(
				"Apple Music 权限", value: vm.authorization.title)
			if vm.authorization == .denied
				|| vm.authorization == .restricted {
				if let url = URL(
					string: UIApplication
						.openSettingsURLString) {
					Link("打开系统设置", destination: url)
				}
			} else if vm.source == .local {
				Button(
					vm.authorization == .authorized
						? "使用 Apple Music 个人曲库"
						: "授权并读取 Apple Music"
				) {
					vm.load(
						.appleMusic, requestAccess: true
					)
				}.accessibilityIdentifier("app.appleMusic")
			}
			if vm.source == .appleMusic {
				Button("切换到本地曲库") { vm.load_songs() }
			}
			Button("重新读取当前曲库", action: vm.retry)
			Menu {
				ForEach(MediaKind.allCases, id: \.self) {
					choice in
					Button(choice.rawValue) {
						kind = choice
						importing = true
					}
				}
			} label: {
				Label(
					"从文件导入",
					systemImage: "square.and.arrow.down")
			}
			.disabled(vm.importing)
			if vm.source == .local && !vm.songs.isEmpty {
				NavigationLink("新建本地播放列表") { PlaylistEditor() }
					.accessibilityIdentifier(
						"playlist.create")
			}
			if let error = importError ?? vm.notice {
				Text(error).foregroundStyle(.secondary)
					.iPodTextStyle(.footnote)
			}
		} header: {
			Text("媒体来源").iPodTextStyle(.footnote)
		} footer: {
			Text(
				"导入会保留原文件，在本机存储副本。导入音频后使用本地曲库。Apple Music 仅访问个人曲库，音量由系统控制。"
			).iPodTextStyle(.footnote)
		}
	}
}

private struct PlaylistEditor: View {
	@EnvironmentObject private var vm: MusicPlayerViewModel
	@Environment(\.dismiss) private var dismiss
	@State private var title = ""
	@State private var order: [Int] = []

	var body: some View {
		Form {
			TextField("列表名称", text: $title).accessibilityIdentifier(
				"playlist.title")
			Section {
				ForEach(vm.songs.indices, id: \.self) { index in
					let song = vm.songs[index]
					Button {
						if let position =
							order.firstIndex(
								of: index) {
							order.remove(
								at: position)
						} else {
							order.append(index)
						}
					} label: {
						HStack {
							TrackArtwork(
								song: song,
								size: 38)
							VStack(
								alignment:
									.leading
							) {
								Text(song.name)
									.lineLimit(
										1
									)
								Text(
									song
										.artist
								).iPodTextStyle(
									.caption1
								)
								.foregroundStyle(
									.secondary
								)
							}
							Spacer()
							if let position =
								order.firstIndex(
									of:
										index
								) {
								Text(
									"\(position + 1)"
								).bold()
							}
						}
					}
					.accessibilityIdentifier(
						"playlist.select.\(index)")
				}
			} header: {
				Text("按选择顺序播放").iPodTextStyle(.footnote)
			}
		}
		.iPodTextStyle(.body)
		.navigationTitle("新建播放列表")
		.toolbar {
			Button("保存") {
				vm.savePlaylist(name: title, indices: order)
				dismiss()
			}.iPodTextStyle(.headline).accessibilityIdentifier(
				"playlist.save"
			)
			.disabled(
				order.isEmpty
					|| title.trimmingCharacters(
						in:
							.whitespacesAndNewlines
					).isEmpty)
		}
		.onChange(of: vm.libraryRevision) { _, _ in dismiss() }
	}
}

#Preview {
	ContentView().environmentObject(MusicPlayerViewModel())
		.environmentObject(AppPreferences())
}
