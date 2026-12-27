import SwiftUI

struct NanoPhotos: View {
	@EnvironmentObject private var vm: MusicPlayerViewModel
	@EnvironmentObject private var nano: NanoState
	@Environment(\.nanoActive) private var active
	private let columns = Array(
		repeating: GridItem(.fixed(70), spacing: 2), count: 4)

	var body: some View {
		if vm.pictures.isEmpty && vm.loadingPhotos {
			ProgressView()
		} else if vm.pictures.isEmpty {
			NanoEmpty(
				message: vm.photoAccess == .denied
					? "照片访问已拒绝" : "暂无照片",
				icon: "photo", isMedia: true)
		} else {
			ScrollViewReader { proxy in
				ScrollView {
					Color.clear.frame(height: 0).id(
						"nano.top")
					LazyVGrid(columns: columns, spacing: 2)
					{
						ForEach(
							vm.pictures.indices,
							id: \.self
						) { index in
							thumbnail(index).id(
								index)
						}
					}.padding(.vertical, 1)
				}
				.onChange(of: active, initial: true) {
					_, visible in
					if visible {
						proxy.scrollTo(nano.photo)
					}
				}
			}
		}
	}

	private func thumbnail(_ index: Int) -> some View
	{
		Button {
			nano.showPhoto(index, count: vm.pictures.count)
		} label: {
			MediaThumbnail(resource: vm.pictures[index])
				.frame(width: 70, height: 70)
				.overlay(
					Rectangle().strokeBorder(
						index == nano.photo
							? Color.blue : .clear,
						lineWidth: 2))
		}
		.buttonStyle(NanoPanelButton())
		.accessibilityAddTraits(index == nano.photo ? .isSelected : [])
		.accessibilityIdentifier("nano.photo.\(index)")
	}
}

struct NanoPhotoViewer: View {
	@EnvironmentObject private var vm: MusicPlayerViewModel
	@EnvironmentObject private var nano: NanoState
	@Environment(\.accessibilityReduceMotion) private var reduceMotion
	@Environment(\.nanoActive) private var active
	@Environment(\.scenePhase) private var phase
	@State private var bars = true
	@State private var running = false
	@State private var pan = CGSize.zero
	@GestureState private var translation = CGSize.zero

	private var motion: Animation? {
		reduceMotion ? nil : .easeOut(duration: 0.2)
	}

	var body: some View {
		ZStack {
			NanoPanels(
				count: vm.pictures.count, selection: nano.photo
			) { index in
				let zoom = nano.zoomed && nano.photo == index
				MediaThumbnail(
					resource: vm.pictures[index],
					fullSize: true
				)
				.scaleEffect(zoom ? 2 : 1)
				.offset(zoom ? bounded(translation) : .zero)
			}
			.contentShape(Rectangle())
			.gesture(
				DragGesture().updating($translation) {
					value, state, _ in
					state = value.translation
				}.onEnded { pan = bounded($0.translation) },
				isEnabled: nano.zoomed
			)
			.onTapGesture(count: 2) {
				running = false
				pan = .zero
				withAnimation(motion) {
					nano.zoomed.toggle()
					bars = !nano.zoomed
				}
			}
			.onTapGesture {
				withAnimation(motion) { bars.toggle() }
			}
			.nanoHomeHold()
			.accessibilityElement(children: .contain)
			.accessibilityIdentifier("nano.viewer")
			if bars {
				VStack(spacing: 0) {
					top
					Spacer()
					controls
				}
				.transition(.opacity)
			}
		}
		.onChange(of: nano.photo) { pan = .zero }
		.onChange(of: phase) { _, state in
			if state != .active {
				running = false
			}
		}
		.task(id: running && active) {
			guard running && active else {
				return
			}
			do {
				while !Task.isCancelled && vm.pictures.count > 1 {
					try await Task.sleep(for: .seconds(3))
					if !Task.isCancelled {
						advance(1)
					}
				}
			} catch {}
		}
	}

	private func bounded(_ delta: CGSize) -> CGSize
	{
		CGSize(
			width: min(144, max(-144, pan.width + delta.width)),
			height: min(144, max(-144, pan.height + delta.height)))
	}

	private var top: some View {
		ZStack {
			Text("\(nano.photo + 1) / \(vm.pictures.count)")
				.font(.system(size: 19, weight: .bold)).shadow(
					radius: 1, y: 1
				)
				.accessibilityIdentifier("nano.photo.position")
			HStack {
				Button {
					nano.back()
				} label: {
					Image(
						systemName:
							"square.grid.3x3.fill"
					)
					.font(.system(size: 24)).frame(
						width: 44, height: 42
					)
					.background(NanoGlass(tint: .black))
				}.accessibilityLabel("缩略图")
					.accessibilityIdentifier("nano.grid")
				Spacer()
			}.padding(.horizontal, 8)
		}.frame(height: 55).background(NanoGlassStrip())
	}

	private var controls: some View {
		HStack {
			Button {
				advance(-1)
			} label: {
				arrow("arrowshape.left.fill")
			}.accessibilityLabel("上一张")
			Spacer()
			Button {
				running.toggle()
				nano.zoomed = false
			} label: {
				arrow(running ? "pause.fill" : "play.fill")
			}
			.accessibilityLabel(running ? "暂停幻灯片" : "播放幻灯片")
			.accessibilityIdentifier("nano.slideshow")
			Spacer()
			Button {
				advance(1)
			} label: {
				arrow("arrowshape.right.fill")
			}.accessibilityLabel("下一张")
		}
		.padding(.horizontal, 5).frame(height: 59).background(
			NanoGlassStrip()
		)
		.buttonStyle(NanoPanelButton())
		.opacity(vm.pictures.count < 2 ? 0.45 : 1)
		.disabled(vm.pictures.count < 2)
	}

	private func arrow(_ symbol: String) -> some View
	{
		Image(systemName: symbol).font(.system(size: 26, weight: .bold))
			.frame(width: 62, height: 56).contentShape(Rectangle())
			.shadow(radius: 1, y: 1)
	}

	private func advance(_ step: Int)
	{
		let count = vm.pictures.count
		guard count > 1 else {
			return
		}
		let next = (nano.photo + step + count) % count
		withAnimation(abs(next - nano.photo) == 1 ? motion : nil) {
			nano.selectPanel(next, photoCount: count, lyrics: false)
		}
	}
}
