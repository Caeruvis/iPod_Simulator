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
	private let cover_size: CGFloat = 96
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
			if showCaption, opening < 0.04,
				vm.albums.indices.contains(selection) {
				VStack(spacing: 0) {
					Text(vm.albums[selection].name)
						.foregroundStyle(.black)
					Text(vm.albums[selection].artist)
						.foregroundStyle(.gray)
				}
				.font(.custom("MyriadPro-Regular", size: 10.5))
				.lineLimit(1)
				.frame(width: 212)
				.offset(y: 50)
				.zIndex(12)
			}
		}
		.frame(width: 288, height: 192)
	}

	private func card(_ album: AlbumGroup, at index: Int) -> some View
	{
		let delta = Double(index) - position
		let distance = abs(delta)
		let direction = delta < 0 ? -1.0 : 1.0
		let side = sin(min(1, distance) * .pi / 2)
		let x = direction * (side * 66 + max(0, distance - 1) * 23)
		let selected = turningAlbum == index
		let flip = selected ? opening : 0
		let face = ClassicAlbumFace(angle: 180 * flip)
		let rotation = face.rotation(side: -direction * side * 58)
		let scale =
			face.showsTracks
			? 0.52 + 0.48 * flip : 1.08 - 0.18 * side + 0.14 * flip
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
			perspective: 0.58 - 0.30 * flip
		)
		.scaleEffect(scale)
		.offset(
			x: x + direction * 144 * away,
			y: face.showsTracks
				? 0 : (-24 + 2 * side) * (1 - 2 * flip)
		)
		.zIndex(10 - distance + flip)
	}

	private func albumFront(_ album: AlbumGroup) -> some View
	{
		VStack(spacing: 0) {
			artwork(album)
				.overlay(
					Rectangle().stroke(
						.black.opacity(0.14),
						lineWidth: 0.6)
				)
				.shadow(
					color: .black.opacity(0.42), radius: 3,
					y: 2)
			artwork(album)
				.scaleEffect(y: -1)
				.frame(height: 22, alignment: .top)
				.clipped()
				.mask(
					LinearGradient(
						colors: [
							.white.opacity(0.3),
							.clear
						],
						startPoint: .top,
						endPoint: .bottom))
		}
		.frame(width: cover_size, height: cover_size + 22)
	}

	@ViewBuilder private func artwork(_ album: AlbumGroup) -> some View
	{
		if let index = album.artworkIndex,
			vm.songs.indices.contains(index) {
			TrackArtwork(song: vm.songs[index], size: cover_size)
		} else {
			ZStack {
				LinearGradient(
					colors: [
						Color(white: 0.86),
						Color(white: 0.58)
					],
					startPoint: .top, endPoint: .bottom)
				Image(systemName: "music.note")
					.font(.system(size: 30, weight: .light))
					.foregroundStyle(Color(white: 0.32))
			}
			.frame(width: cover_size, height: cover_size)
		}
	}

	private func album_back(_ album: AlbumGroup) -> some View
	{
		VStack(spacing: 0) {
			VStack(spacing: 0) {
				Text(album.name)
					.font(
						.custom(
							"MyriadPro-Regular",
							size: 13)
					)
					.fontWeight(.semibold)
					.foregroundStyle(.black)
					.lineLimit(1)
				Text(album.artist)
					.font(
						.custom(
							"MyriadPro-Regular",
							size: 10)
					)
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
		.font(.custom("MyriadPro-Regular", size: 10.5))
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
