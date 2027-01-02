//
//  CoverFlowEffect.swift
//  iPod Simulator
//
//  Created by 杨哲仁 on 2025/7/3.
//

import SwiftUI

struct CoverFlowEffect: View {
	@Environment(\.accessibilityReduceMotion) private var reduceMotion
	@EnvironmentObject private var vm: MusicPlayerViewModel
	@State private var ready = false
	@State private var motion: ClassicCoverMotion?
	let page: ClassicPage

	var body: some View {
		let index = min(page.cursor, max(0, vm.albums.count - 1))
		TimelineView(.animation(paused: motion == nil)) { _ in
			let now = CACurrentMediaTime()
			let position =
				motion?.position(at: now) ?? Double(index)
			let opening =
				motion?.opening(at: now)
				?? (page.albumOpen ? 1 : 0)
			CoverDeck(
				position: position, opening: opening,
				selection: index,
				turningAlbum: motion?.turningAlbum ?? index,
				rowSelection: page.albumOpen
					? page.albumRow
					: (motion?.closingRow ?? page.albumRow),
				showCaption: (reduceMotion || ready)
					&& abs(position - Double(index)) < 0.02)
		}
		.frame(width: 288, height: 192)
		.background(.white)
		.clipped()
		.contentShape(.accessibility, Rectangle())
		.onChange(of: page) { old, new in
			guard !reduceMotion,
				old.cursor != new.cursor
					|| old.albumOpen != new.albumOpen
			else {
				return
			}
			motion = ClassicCoverMotion(
				from: old, to: new, now: CACurrentMediaTime(),
				previous: motion)
		}
		.onChange(of: reduceMotion) { motion = nil }
		.task {
			try? await Task.sleep(for: .milliseconds(210))
			if !Task.isCancelled {
				ready = true
			}
		}
		.task(id: motion?.end) {
			guard let end = motion?.end else {
				return
			}
			try? await Task.sleep(
				for: .seconds(
					max(0, end - CACurrentMediaTime())))
			if !Task.isCancelled && motion?.end == end {
				motion = nil
			}
		}
		.accessibilityElement(children: .ignore)
		.accessibilityIdentifier("classic.cover")
		.accessibilityLabel(
			vm.albums.indices.contains(index)
				? vm.albums[index].name : ""
		)
		.accessibilityValue(
			page.albumOpen ? "歌曲 \(page.albumRow + 1)" : "专辑")
	}
}

/// Interpolate the wheel position, then lay out each album at that position.
/// This keeps the depth order continuous when a second tick arrives mid-turn.
private struct CoverDeck: View {
	@EnvironmentObject private var vm: MusicPlayerViewModel
	@Environment(\.accessibilityReduceMotion) private var reduceMotion
	let position: Double
	let opening: Double
	let selection: Int
	let turningAlbum: Int
	let rowSelection: Int
	let showCaption: Bool
	// Estimated from the classic's 4:3 LCD. Rotate about the artwork itself.
	private let cover_size: CGFloat = 120
	private let open_card_width: CGFloat = 214
	private let open_card_height: CGFloat = 150

	var body: some View {
		let center = Int(position.rounded())
		let first = min(vm.albums.count, max(0, center - 5))
		let end = max(first, min(vm.albums.count, center + 6))
		ZStack {
			ForEach(first ..< end, id: \.self) { index in
				card(vm.albums[index], at: index)
			}
		}
		.frame(width: 288, height: 192)
		.overlay(alignment: .bottom) {
			if showCaption, opening < 0.04,
				vm.albums.indices.contains(selection) {
				caption(vm.albums[selection])
			}
		}
	}

	private func card(_ album: AlbumGroup, at index: Int) -> some View
	{
		let delta = Double(index) - position
		let distance = abs(delta)
		let direction = delta < 0 ? -1.0 : 1.0
		let travel = min(1, distance)
		let side = sin(travel * .pi / 2)
		let x = direction * (travel * 70 + max(0, distance - 1) * 27)
		let selected = turningAlbum == index
		let flip = selected ? opening : 0
		let face = ClassicAlbumFace(angle: 180 * flip)
		let rotation = face.rotation(side: -direction * side * 58)
		let scale =
			face.showsTracks
			? 0.52 + 0.48 * flip : 1 - 0.36 * travel
		let away = selected ? 0 : opening
		return Group {
			if face.showsTracks {
				album_back(album)
			} else {
				albumFront(album)
			}
		}
		.rotation3DEffect(
			.degrees(rotation), axis: (x: 0, y: 1, z: 0),
			perspective: 0.46 - 0.18 * flip
		)
		.scaleEffect(scale)
		.offset(
			x: x + direction * 144 * away,
			y: face.verticalOffset
		)
		.zIndex(10 - distance + flip)
	}

	private func albumFront(_ album: AlbumGroup) -> some View
	{
		let song = album.artworkIndex.flatMap { index in
			vm.songs.indices.contains(index) ? vm.songs[index] : nil
		}
		return ClassicArtwork(
			song: song, size: cover_size, presentation: .jacket)
	}

	private func caption(_ album: AlbumGroup) -> some View
	{
		VStack(spacing: 2) {
			Text(album.name).font(.iPod(15, weight: .semibold))
			Text(album.artist).font(.iPod(14))
		}
		.foregroundStyle(.black)
		.lineLimit(1)
		.frame(width: 264, height: 34)
		.padding(.bottom, 9)
	}

	private func album_back(_ album: AlbumGroup) -> some View
	{
		VStack(spacing: 0) {
			VStack(spacing: 0) {
				Text(album.name)
					.font(.iPod(13, weight: .semibold))
					.foregroundStyle(.black)
					.lineLimit(1)
				Text(album.artist)
					.font(.iPod(10))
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
							album.song_indices
								.indices,
							id: \.self
						) { row in
							let index =
								album
								.song_indices[
									row]
							if vm.songs.indices
								.contains(index) {
								song_row(
									vm.songs[
										index
									],
									number:
										row
										+ 1,
									is_selected:
										row
										== rowSelection
								)
								.id(row)
							}
						}
					}
				}
				.scrollIndicators(.hidden)
				.onAppear {
					proxy.scrollTo(
						rowSelection,
						anchor: .center)
				}
				.onChange(of: rowSelection) {
					_, new_index in
					withAnimation(
						reduceMotion
							? nil
							: .linear(duration: 0.1)
					) {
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
		.font(.iPod(10.5))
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

}
