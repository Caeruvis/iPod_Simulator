import SwiftUI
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
		ZStack {
			LinearGradient(
				colors: [
					Color(
						uiColor:
							.secondarySystemBackground
					), Color(uiColor: .systemBackground)
				],
				startPoint: .topLeading,
				endPoint: .bottomTrailing
			).ignoresSafeArea()
			VStack(spacing: 0) {
				HStack {
					Spacer()
					Button {
						shuffle.clearTransient()
						memos.stop()
						radio.stop()
						showSettings = true
					} label: {
						Image(systemName: "gearshape")
							.font(
								.system(
									size:
										21,
									weight:
										.medium
								)
							)
							.frame(
								width: 44,
								height: 44
							)
							.background(
								.thinMaterial,
								in: Circle())
					}
					.foregroundStyle(.primary)
					.accessibilityLabel("应用设置")
					.accessibilityIdentifier("app.settings")
				}
				.padding(.horizontal, 18).padding(.top, 6)
				GeometryReader { geometry in
				  let size = designSize
				  let scale = max(
				    0.1,
				    min(
				      1.16, (geometry.size.width - 24) / size.width,
				      (geometry.size.height - 24) / size.height))
				  device.frame(width: size.width, height: size.height)
				    .scaleEffect(scale)
				    .position(x: geometry.size.width / 2, y: geometry.size.height / 2)
				}
				.padding(.bottom, 22)
			}
		}
		.environmentObject(classic)
		.environmentObject(nano)
		.environmentObject(radio)
		.environmentObject(log)
		.environmentObject(memos)
		.environmentObject(shuffle)
		.preferredColorScheme(settings.appearance.scheme)
		.sheet(isPresented: $showSettings) {
			SettingsView()
				.environmentObject(settings)
				.environmentObject(vm)
				.preferredColorScheme(
					settings.appearance.scheme)
		}
		.onChange(of: phase) { _, newPhase in
			if newPhase == .active {
				vm.checkAuthorization()
			} else {
				vm.savePosition()
			}
		}
		.onChange(of: vm.current_song?.id) { _, id in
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

	private var designSize: CGSize {
		switch settings.device {
		case .classic:
			CGSize(width: 340, height: 569)
		case .shuffle:
			CGSize(width: 327, height: 420)
		case .nano:
			CGSize(width: 340, height: 360)
		}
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
	@EnvironmentObject private var vm: MusicPlayerViewModel
	@Environment(\.dismiss) private var dismiss
	@State private var importing = false
	@State private var kind: MediaKind = .music
	@State private var importError: String?

	var body: some View {
		NavigationStack {
			Form {
				Section("设备") {
					ForEach(DeviceStyle.allCases) {
						device in
						Button {
							settings.device = device
							dismiss()
						} label: {
							HStack {
								Label(
									device
										.rawValue,
									systemImage:
										device
										.symbol
								)
								.foregroundStyle(
									.primary
								)
								Spacer()
								if settings
									.device
									== device {
									Image(
										systemName:
											"checkmark"
									).bold()
								}
							}.contentShape(
								Rectangle())
						}
						.accessibilityIdentifier(
							"device.\(String(describing: device))"
						)
						.accessibilityAddTraits(
							settings.device
								== device
								? .isSelected
								: [])
					}
				}
				Section("外观与反馈") {
					Picker(
						"机身颜色",
						selection: $settings.finish
					) {
						ForEach(
							ShellFinish.allCases,
							id: \.self
						) { finish in
							Text(finish.rawValue)
								.tag(finish)
						}
					}
					Picker(
						"深色模式",
						selection: $settings.appearance
					) {
						ForEach(
							Appearance.allCases,
							id: \.self
						) { mode in
							Text(mode.rawValue).tag(
								mode)
						}
					}
					Toggle("触感", isOn: $settings.haptics)
						.accessibilityIdentifier(
							"app.haptics")
					Toggle("提示音", isOn: $settings.sounds)
						.accessibilityIdentifier(
							"app.sounds")
					Toggle(
						"Shuffle 语音播报",
						isOn: $settings.voiceOver
					).accessibilityIdentifier("app.voice")
				}
				librarySection
				Section {
					LabeledContent(
						"版本",
						value: Bundle.main.object(
							forInfoDictionaryKey:
								"CFBundleShortVersionString"
						) as? String ?? "dev")
					Link(
						"项目源代码",
						destination: URL(
							string:
								"https://github.com/Caeruvis/iPod_Simulator"
						)!)
					Text(
						"iPod Simulator · © Caerulues · MIT"
					).font(.footnote).foregroundStyle(
						.secondary)
				} header: {
					Text("关于项目")
				}
			}
			.navigationTitle("应用设置")
			.navigationBarTitleDisplayMode(.inline)
			.toolbar {
				ToolbarItem(placement: .confirmationAction) {
					Button("完成") { dismiss() }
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
							urls, kind: kind)
					}
				case .failure(let error):
					importError = error.localizedDescription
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
				.font(.footnote).foregroundStyle(.secondary)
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
				Text(error).foregroundStyle(.secondary).font(
					.footnote)
			}
		} header: {
			Text("曲库与媒体")
		} footer: {
			Text(
				"导入会保留原文件，在本机存储副本。导入音频后使用本地曲库。Apple Music 仅访问个人曲库，音量由系统控制。"
			)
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
			Section("按选择顺序播放") {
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
								).font(.caption)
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
			}
		}
		.navigationTitle("新建播放列表")
		.toolbar {
			Button("保存") {
				vm.savePlaylist(name: title, indices: order)
				dismiss()
			}.accessibilityIdentifier("playlist.save")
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
