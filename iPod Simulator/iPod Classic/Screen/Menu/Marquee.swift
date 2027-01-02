//
//  Marquee.swift
//  iPod Simulator
//
//  Created by 杨哲仁 on 2025/7/7.
//

import SwiftUI

struct MarqueeText: View {
	let text: String
	var font: Font = .iPod(20)
	var height: CGFloat = 30
	var behavior: MarqueeLayout.Behavior = .characterLimitOrOverflow
	let speed: CGFloat = 40
	let delay: Double = 3.0
	let container_wid: Int = 20
	@State private var text_width: CGFloat = 0
	@State private var char_width: CGFloat = 0
	@State private var began = Date()

	var body: some View {
		GeometryReader { geometry in
		  let fits = behavior == .overflowAfterPause && text_width <= geometry.size.width
		  TimelineView(.animation(paused: fits)) { timeline in
		    marquee_frame(width: geometry.size.width, at: timeline.date)
		  }
		}
		.frame(height: height)
		.clipped()
	}

	private func marquee_frame(width: CGFloat, at date: Date) -> some View
	{
		let layout = MarqueeLayout(
			text: text, text_width: text_width,
			character_width: char_width,
			container_width: width,
			time: max(0, date.timeIntervalSince(began)),
			speed: speed, delay: delay,
			character_limit: container_wid, behavior: behavior
		)
		return Group {
			if layout.needs_scrolling {
				scrolling_text(layout: layout, width: width)
			} else {
				HStack { measured_title }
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
			  Color.clear.onAppear {
			    text_width = geometry.size.width
			    char_width = text_width / CGFloat(max(1, text.count))
			  }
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
		.mask(
			LinearGradient(
				gradient: Gradient(
					stops: gradient_stops(for: layout)),
				startPoint: .leading, endPoint: .trailing
			)
		)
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
			Text("正在播放").font(.iPod(22))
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
	ContentView().environmentObject(vm).environmentObject(AppPreferences())
}
