import SwiftUI

struct MainMenuView: View {
	@EnvironmentObject private var vm: MusicPlayerViewModel
	@EnvironmentObject private var menu: MenuCase
	@EnvironmentObject private var settings: AppPreferences
	@Environment(\.accessibilityReduceMotion) private var reduceMotion
	@State private var slide: ClassicSlide?

	private var current: ClassicFrame {
		ClassicFrame(page: menu.page, layer: menu.layer)
	}

	var body: some View {
		ZStack {
			TimelineView(.animation(paused: slide == nil)) { _ in
				pages(at: CACurrentMediaTime())
			}

			if let letter = menu.fast_scroll_letter {
				Text(letter)
					.font(
						.custom(
							"MyriadPro-Regular",
							size: 54)
					)
					.foregroundStyle(.white)
					.frame(width: 92, height: 92)
					.background(
						.black.opacity(0.72),
						in: RoundedRectangle(
							cornerRadius: 10))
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
		.frame(width: 288, height: 216)
		.foregroundStyle(.black)
		.clipped()
		.onChange(of: current) { old, new in
			if let active = slide, active.to.state == new.state {
				slide?.to = new
			} else if old.state != new.state {
				turn(from: old, to: new)
			}
		}
		.onChange(of: reduceMotion) { slide = nil }
		.onDisappear { slide = nil }
		.task(id: slide?.end) {
			guard let active = slide else {
				return
			}
			let remaining = max(
				0, active.end - CACurrentMediaTime())
			try? await Task.sleep(for: .seconds(remaining))
			guard !Task.isCancelled, slide?.end == active.end else {
				return
			}
			// A third page requested mid-slide follows the visible destination.
			let last = slide?.to ?? active.to
			slide = nil
			if last.state != current.state {
				turn(from: last, to: current)
			}
		}
	}

	private func turn(from old: ClassicFrame, to new: ClassicFrame)
	{
		guard !reduceMotion else {
			return
		}
		let now = CACurrentMediaTime()
		if let active = slide, active.end > now,
			active.from.state != new.state {
			return
		}
		slide = ClassicSlide(
			from: slide?.to ?? old, to: new,
			direction: menu.navigation_direction, now: now,
			reversing: slide)
	}

	private func pages(at time: TimeInterval) -> some View
	{
		let frames = slide.map { [$0.from, $0.to] } ?? [current]
		let split = frames.filter(\.split)
		let full = frames.filter { !$0.split }
		return ZStack {
			if let preview = split.last {
				HStack(spacing: 0) {
					ZStack {
						ForEach(split, id: \.state) {
							frame in
							leftMenu(frame.page)
								.offset(
									x:
										position(
											frame,
											time
										)
										.left
								)
								.accessibilityHidden(
									frame
										.state
										!= current
										.state
								)
						}
					}
					.frame(width: 144, height: 216)
					.clipped()

					RandomCoverView(
						kind: previewKind(preview.page)
					)
					.frame(width: 144, height: 216)
					.overlay(alignment: .bottomLeading) {
						LinearGradient(
							colors: [
								.black.opacity(
									0.22),
								.clear
							],
							startPoint: .leading,
							endPoint: .trailing
						)
						.frame(width: 4, height: 192)
					}
					.offset(
						x: position(preview, time)
							.preview
					)
					.accessibilityHidden(true)
				}
			}
			ForEach(full, id: \.state) { frame in
				let offset = position(frame, time)
				fullPage(frame)
					.frame(width: 288, height: 216)
					.background(.white)
					.clipped()
					.offset(x: offset.full)
					.zIndex(
						offset.coverInBackground
							? -1 : 1
					)
					.allowsHitTesting(
						frame.state == current.state
					)
					.accessibilityHidden(
						frame.state != current.state)
			}
		}
		.frame(width: 288, height: 216)
	}

	private func position(_ frame: ClassicFrame, _ time: TimeInterval)
		-> ClassicSlide.Position
	{
		slide?.position(of: frame.state, at: time) ?? .init()
	}

	private func leftMenu(_ page: ClassicPage) -> some View
	{
		let items =
			switch page.state {
			case .music:
				menu.music_items
			case .shuffleSongs:
				menu.shuffle_items
			default:
				menu.root_items
			}
		return VStack(alignment: .leading, spacing: 0) {
			TopBarView(
				current_menu_title: menu.title(for: page.state))
			ClassicRows(count: items.count, page: page) { index in
				let checked =
					page.state == .shuffleSongs
					? vm.shuffleEnabled == (index == 0)
					: nil
				ClassicLabel(
					title: items[index],
					selected: index == page.cursor,
					checked: checked
				)
				.accessibilityValue(
					checked == true
						? menu.label("当前设置") : "")
			}
		}
		.frame(width: 144, height: 216)
		.background(.white)
	}

	private func previewKind(_ page: ClassicPage) -> ClassicPreviewKind
	{
		if page.state == .shuffleSongs {
			return .shuffle
		}
		guard page.state == .root else {
			return .music
		}
		switch page.cursor {
		case 0:
			return .music
		case 1:
			return .video
		case 2:
			return .photos
		case 3:
			return .shuffle
		case 4:
			return .now_playing
		default:
			return .settings
		}
	}

	@ViewBuilder private func fullPage(_ frame: ClassicFrame) -> some View
	{
		if frame.state == .video {
			VideoView(page: frame.page)
		} else if frame.state == .now_playing {
			MusicPlaying(vm: vm, layer: frame.layer)
		} else {
			VStack(spacing: 0) {
				TopBarView(
					current_menu_title: menu.title(
						for: frame.state),
					displayTitle: frame.state == .picture
						&& !menu.english ? "图片" : nil)
				detail(frame).frame(
					width: 288, height: 192, alignment: .top
				)
			}
		}
	}

	@ViewBuilder private func detail(_ frame: ClassicFrame) -> some View
	{
		let page = frame.page
		switch frame.state {
		case .songs:
			Allsongs(group: vm.classicTracks, page: page)
		case .tracks(let group):
			Allsongs(group: group, page: page)
		case .coverflow:
			if vm.albums.isEmpty {
				ClassicEmpty()
			} else {
				CoverFlowEffect(page: page)
			}
		case .picture:
			PictureView(page: page)
		case .groups(let category):
			let groups = vm.groups(category)
			if groups.isEmpty {
				ClassicEmpty()
			} else {
				ClassicRows(count: groups.count, page: page) {
					index in
					let item = groups[index]
					ClassicLabel(
						title: item.name,
						value: "\(item.indices.count)",
						selected: page.cursor == index)
				}
			}
		case .settings:
			ClassicRows(
				count: ClassicSetting.allCases.count, page: page
			) { index in
				let setting = ClassicSetting.allCases[index]
				ClassicLabel(
					title: menu.label(setting.rawValue),
					value: menu.value(
						for: setting, player: vm,
						preferences: settings),
					selected: page.cursor == index)
			}
		case .about:
			about
		default:
			EmptyView()
		}
	}

	private var about: some View {
		VStack(spacing: 7) {
			Image(systemName: "ipod").font(.system(size: 39))
			Text("iPod Simulator").font(.headline)
			Text("Classic · " + menu.label(vm.source.rawValue))
			Text(
				"\(menu.label("歌曲"))  \(vm.songs.count)    \(menu.label("专辑"))  \(vm.albums.count)"
			)
			if let version = Bundle.main.infoDictionary?[
				"CFBundleShortVersionString"] as? String {
				Text("v\(version) · © Caerulues · MIT")
					.foregroundStyle(.secondary)
			}
		}.font(.subheadline).frame(maxHeight: .infinity)
	}
}

struct ClassicRows<Row: View>: View {
	let count: Int
	let page: ClassicPage
	@ViewBuilder let row: (Int) -> Row

	var body: some View {
		let first = max(
			0, min(count - page.capacity, page.firstVisible))
		let stop = min(count, first + page.capacity)
		VStack(spacing: 0) {
			ForEach(first ..< stop, id: \.self) { index in
				let selected = index == page.cursor
				row(index)
					.frame(maxWidth: .infinity)
					.frame(
						height: 192
							/ CGFloat(page.capacity)
					)
					.foregroundStyle(
						selected ? .white : .black
					)
					.background {
						if selected {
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
						selected ? .isSelected : [])
			}
			Spacer(minLength: 0)
		}
		.frame(height: 192, alignment: .top)
		.overlay(alignment: .topTrailing) {
			if page.capacity == 8 && count > page.capacity {
				let height = max(
					8,
					192 * CGFloat(page.capacity)
						/ CGFloat(count))
				let offset =
					(192 - height) * CGFloat(first)
					/ CGFloat(count - page.capacity)
				Capsule().fill(.gray.opacity(0.6)).frame(
					width: 2, height: height
				).offset(y: offset)
			}
		}
		.clipped()
	}
}

struct ClassicLabel: View {
	let title: String
	var value: String? = nil
	let selected: Bool
	var checked: Bool? = nil

	var body: some View {
		HStack {
			Text(title).font(.custom("MyriadPro-Regular", size: 15))
				.lineLimit(1).minimumScaleFactor(0.83)
			Spacer(minLength: 2)
			if let checked {
				if checked {
					Image(systemName: "checkmark")
						.accessibilityHidden(true)
				}
			} else if let value {
				Text(value).font(.system(size: 13)).lineLimit(1)
			} else if selected {
				Image(systemName: "chevron.right")
			}
		}
		.padding(.horizontal, 5)
	}
}

struct ClassicEmpty: View {
	@EnvironmentObject private var menu: MenuCase
	@EnvironmentObject private var vm: MusicPlayerViewModel
	var media: MediaKind? = nil

	var body: some View {
		VStack(spacing: 9) {
			if media != nil && vm.loadingPhotos {
				ProgressView()
				Text(menu.english ? "Loading…" : "正在加载…")
			} else if let media {
				Image(
					systemName: media == .photo
						? "photo" : "film"
				).font(.title)
				Text(
					menu.label(
						media == .photo
							? "暂无照片" : "暂无视频"))
				if vm.photoAccess == .denied
					|| vm.photoAccess == .restricted {
					Text(
						menu.english
							? "Photos access unavailable"
							: "系统照片访问权限"
								+ vm.photoAccess
								.photoTitle
					)
					.font(.caption)
				}
				Text(
					menu.english
						? "Settings → Library & Media"
						: "在「设置 → 曲库与媒体」中导入"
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
						? "Settings → Library & Media · MENU to go back"
						: "设置 → 曲库与媒体 · 按 MENU 返回"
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
