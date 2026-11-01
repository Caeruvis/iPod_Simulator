//
//  Marquee.swift
//  iPod Simulator
//
//  Created by 杨哲仁 on 2025/7/7.
//

import SwiftUI

struct MarqueeText: View {
	let text: String
	let font: Font = .title3
	let speed: CGFloat = 40
	let delay: Double = 3.0
	let container_wid: Int = 20
	@State private var text_width: CGFloat = 0
	@State private var char_width: CGFloat = 0

	var body: some View {
		GeometryReader { geometry in
		  TimelineView(.animation) { timeline in
		    marquee_frame(width: geometry.size.width, at: timeline.date)
		  }
		}
		.frame(height: 30)
		.clipped()
	}

	private func marquee_frame(width: CGFloat, at date: Date) -> some View
	{
		let layout = MarqueeLayout(
			text: text, text_width: text_width,
			character_width: char_width,
			container_width: width,
			time: date.timeIntervalSinceReferenceDate,
			speed: speed, delay: delay,
			character_limit: container_wid
		)
		return Group {
			if layout.needs_scrolling {
				scrolling_text(layout: layout, width: width)
			} else {
				HStack { title }
			}
		}
	}

	private var title: some View {
		Text(text)
			.font(font)
			.lineLimit(1)
			.fixedSize()
	}

	private var measured_title: some View {
		title.background(
			GeometryReader { geometry in
			  Color.clear.onAppear { text_width = geometry.size.width }
			}
		)
	}

	private func scrolling_text(layout: MarqueeLayout, width: CGFloat)
		-> some View
	{
		HStack(spacing: 30) {
			measured_title
			title
		}
		.offset(x: layout.offset)
		.frame(width: width, alignment: .leading)
		.background(text_measurement)
		.background(character_measurement)
		.mask(
			LinearGradient(
				gradient: Gradient(
					stops: gradient_stops(for: layout)),
				startPoint: .leading, endPoint: .trailing
			)
		)
	}

	private var text_measurement: some View {
		GeometryReader { geometry in
		  Color.clear.onAppear { text_width = geometry.size.width / 2 }
		}
	}

	private var character_measurement: some View {
		GeometryReader { geometry in
		  Color.clear.onAppear {
		    char_width = text.isEmpty ? 0 : geometry.size.width / CGFloat(text.count)
		  }
		}
	}

	private func gradient_stops(for layout: MarqueeLayout) -> [Gradient
		.Stop]
	{
		if layout.is_scrolling {
			return [
				.init(color: .clear, location: 0),
				.init(
					color: .black,
					location: layout.fade_fraction),
				.init(
					color: .black,
					location: 1 - layout.fade_fraction),
				.init(color: .clear, location: 1)
			]
		}
		return [
			.init(color: .black, location: 0),
			.init(
				color: .black,
				location: 1 - layout.fade_fraction),
			.init(color: .clear, location: 1)
		]
	}
}

struct MarqueeTest: View {
	var body: some View {
		VStack(spacing: 20) {
			Text("正在播放").font(.title2)
			MarqueeText(
				text: "大地の閾を探して -Looking for Edge of Ground-"
			)
			.frame(height: 30)
			.padding(.horizontal, 20)
		}
		.padding()
	}
}

#Preview {
	let vm = MusicPlayerViewModel()
	ContentView().environmentObject(vm)
}
