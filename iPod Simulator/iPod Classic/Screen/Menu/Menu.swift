import SwiftUI

struct MainMenuView: View {
	@EnvironmentObject private var vm: MusicPlayerViewModel
	@EnvironmentObject private var menu: MenuCase
	@Environment(\.accessibilityReduceMotion) private var reduceMotion

	var body: some View {
		ZStack {
			Color.white
			currentPage
				.frame(width: 288, height: 216)
				.background(Color.white)
				.id(menu.menu_state)
				.transition(
					reduceMotion
						? .opacity
						: .push(
							from: menu
								.navigation_direction
								== .forward
								? .trailing
								: .leading))

			if let letter = menu.fast_scroll_letter {
				Text(letter)
					.font(
						.system(
							size: 54,
							weight: .medium)
					)
					.foregroundStyle(.white)
					.frame(width: 92, height: 92)
					.background(
						.black.opacity(0.72),
						in: RoundedRectangle(
							cornerRadius: 10)
					)
					.transition(.opacity)
			}
			if let error = vm.playbackError {
				Text(error).font(.caption).lineLimit(3)
					.multilineTextAlignment(.center)
					.foregroundStyle(.white).padding(12)
					.frame(maxWidth: 260)
					.background(
						.black.opacity(0.86),
						in: RoundedRectangle(
							cornerRadius: 8)
					)
					.accessibilityIdentifier(
						"classic.error")
			}
		}
		.foregroundStyle(.black)
		.clipped()
	}

	@ViewBuilder private var currentPage: some View {
		switch menu.menu_state {
		case .root:
			split(items: menu.root_items, preview: rootPreview)
		case .music:
			split(items: menu.music_items, preview: .music)
		case .video:
			VideoView()
		case .picture where menu.page.photoOpen:
			PictureView()
		default:
			VStack(spacing: 0) {
				TopBarView(current_menu_title: menu.title)
				detail.frame(
					width: 288, height: 192, alignment: .top
				)
			}
		}
	}

	@ViewBuilder private var detail: some View {
		switch menu.menu_state {
		case .songs:
			Allsongs(group: vm.allTracks)
		case .tracks(let group):
			Allsongs(group: group)
		case .now_playing:
			MusicPlaying(vm: vm)
		case .coverflow:
			if vm.albums.isEmpty {
				ClassicEmpty()
			} else {
				CoverFlowEffect()
			}
		case .picture:
			PictureView()
		case .groups(let category):
			let groups = vm.groups(category)
			if groups.isEmpty {
				ClassicEmpty()
			} else {
				ClassicRows(count: groups.count) { index in
					let item = groups[index]
					ClassicLabel(
						title: item.name,
						value: "\(item.indices.count)",
						selected: menu.selected_index
							== index)
				}
			}
		case .settings:
			ClassicRows(count: ClassicSetting.allCases.count) {
				index in
				let setting = ClassicSetting.allCases[index]
				ClassicLabel(
					title: menu.label(setting.rawValue),
					value: menu.value(
						for: setting, player: vm),
					selected: menu.selected_index == index)
			}
		case .about:
			VStack(spacing: 7) {
				Image(systemName: "ipod").font(
					.system(size: 39))
				Text("iPod Simulator").font(.headline)
				Text(
					"Classic · "
						+ menu.label(vm.source.rawValue)
				)
				Text(
					"\(menu.label("歌曲"))  \(vm.songs.count)    \(menu.label("专辑"))  \(vm.albums.count)"
				)
				Text("© Caerulues · MIT").foregroundStyle(
					.secondary)
			}.font(.subheadline).frame(maxHeight: .infinity)
		default:
			EmptyView()
		}
	}

	private func split(items: [String], preview: ClassicPreviewKind)
		-> some View
	{
		HStack(spacing: 0) {
			VStack(alignment: .leading, spacing: 0) {
				TopBarView(current_menu_title: menu.title)
				ClassicRows(count: items.count) { index in
					ClassicLabel(
						title: items[index],
						selected: index
							== menu.selected_index)
				}
			}
			.frame(width: 144, height: 216)
			.background(.white)
			RandomCoverView(kind: preview)
				.frame(width: 144, height: 216)
				.overlay(alignment: .leading) {
					LinearGradient(
						colors: [
							.black.opacity(0.18),
							.clear
						],
						startPoint: .leading,
						endPoint: .trailing
					).frame(width: 5)
				}
		}
		.frame(width: 288, height: 216)
		.modifier(
			MergePreview(
				active: menu.is_merging_from_cover_flow
					&& !reduceMotion))
	}

	private var rootPreview: ClassicPreviewKind {
		switch menu.selected_index {
		case 0:
			.music
		case 1:
			.video
		case 2:
			.photos
		case 3:
			.shuffle
		case 4:
			.now_playing
		default:
			.settings
		}
	}
}

private struct MergePreview: ViewModifier {
	let active: Bool
	@State private var settled = false
	func body(content: Content) -> some View
	{
		content.scaleEffect(x: active && !settled ? 1.28 : 1, y: 1)
			.onAppear {
				withAnimation(ClassicMotion.menu_transition) {
					settled = true
				}
			}
	}
}

/// Render a fixed window of rows. Restoring the cursor also restores the viewport.
struct ClassicRows<Row: View>: View {
	@EnvironmentObject private var menu: MenuCase
	let count: Int
	var capacity = 8
	@ViewBuilder let row: (Int) -> Row

	var body: some View {
		let start = max(
			0,
			min(
				count - capacity,
				menu.selected_index - capacity + 1))
		let stop = min(count, start + capacity)
		VStack(spacing: 0) {
			ForEach(start ..< stop, id: \.self) { index in
				row(index)
					.frame(maxWidth: .infinity)
					.frame(height: 192 / CGFloat(capacity))
					.foregroundStyle(
						index == menu.selected_index
							? .white : .black
					)
					.background {
						if index == menu.selected_index {
							LinearGradient(
								colors: [
									.skyblue,
									.blue
								],
								startPoint:
									.top,
								endPoint:
									.bottom)
						}
					}
					.accessibilityElement(
						children: .combine
					)
					.accessibilityIdentifier(
						"classic.row.\(index)"
					)
					.accessibilityAddTraits(
						index == menu.selected_index
							? .isSelected : [])
			}
			Spacer(minLength: 0)
		}
		.frame(height: 192, alignment: .top)
		.overlay(alignment: .trailing) {
			if count > capacity {
				let height = max(
					10,
					192 * CGFloat(capacity) / CGFloat(count)
				)
				let offset =
					(192 - height) * CGFloat(start)
					/ CGFloat(count - capacity)
				ZStack(alignment: .top) {
					Color.gray.opacity(0.12)
					Capsule().fill(.secondary).frame(
						height: height
					).offset(y: offset)
				}.frame(width: 3)
			}
		}
	}
}

struct ClassicLabel: View {
	let title: String
	var value: String? = nil
	let selected: Bool

	var body: some View {
		HStack(spacing: 3) {
			Text(title).lineLimit(1).minimumScaleFactor(0.83)
			Spacer(minLength: 2)
			if let value {
				Text(value).font(.system(size: 13)).lineLimit(1)
			} else if selected {
				Image(systemName: "chevron.right").font(
					.system(size: 11, weight: .bold))
			}
		}
		.font(.system(size: 14, weight: .medium))
		.padding(.leading, 6).padding(.trailing, 8)
	}
}

struct ClassicEmpty: View {
	@EnvironmentObject private var menu: MenuCase
	@EnvironmentObject private var vm: MusicPlayerViewModel
	var media: MediaKind? = nil

	var body: some View {
		VStack(spacing: 9) {
			if let media {
				Image(
					systemName: media == .photo
						? "photo" : "film"
				).font(.title)
				Text(
					menu.label(
						media == .photo
							? "暂无照片" : "暂无视频"))
				Text(
					menu.english
						? "Import from app settings"
						: "可在应用设置中导入"
				).font(.caption)
			} else if vm.libraryState == .loading || vm.preparing {
				ProgressView()
				Text(menu.english ? "Loading…" : "正在加载…")
			} else if case .failed(let error) = vm.libraryState {
				Image(systemName: "exclamationmark.triangle")
					.font(.title)
				Text(error)
				Text(
					menu.english
						? "Press center to retry"
						: "按中心键重试"
				).font(.caption)
			} else {
				Image(systemName: "music.note.list").font(
					.title)
				Text(
					menu.label(
						vm.songs.isEmpty
							? "暂无歌曲" : "暂无内容"))
				Text(
					menu.english
						? "Check app settings · MENU to go back"
						: "可在应用设置中添加 · 按 MENU 返回"
				)
				.font(.caption)
			}
		}
		.foregroundStyle(Color(white: 0.35))
		.font(.subheadline)
		.frame(maxWidth: .infinity, maxHeight: .infinity)
		.accessibilityIdentifier("classic.empty")
	}
}
