//
//  TopBarView.swift
//  iPod Simulator
//
//  Created by 杨哲仁 on 2025/7/26.
//

import SwiftUI

struct TopBarView: View {
	@EnvironmentObject var vm: MusicPlayerViewModel
	@StateObject private var monitor = BatteryMonitor()

	let current_menu_title: String

	var body: some View {
		ZStack {
			LinearGradient(
				colors: [.white, .gray.opacity(0.4), .gray],
				startPoint: .top, endPoint: .bottom
			).frame(height: 24)

			HStack {
				Text(current_menu_title).font(
					.custom("MyriadPro-Regular", size: 15)
				).padding(.leading, 5)

				Spacer()

				if !vm.is_playing {
					Image(systemName: "play.fill").overlay(
						LinearGradient(
							colors: [
								.blue,
								.skyblue
									.opacity(
										0.9
									),
								.blue
							], startPoint: .top,
							endPoint: .bottom)
					).mask(Image(systemName: "play.fill"))
						.shadow(color: .gray, radius: 1)
				} else {
					Image(systemName: "pause.fill").overlay(
						LinearGradient(
							colors: [
								.blue,
								.skyblue
									.opacity(
										1
									),
								.blue
							], startPoint: .top,
							endPoint: .bottom)
					).mask(Image(systemName: "pause.fill"))
						.shadow(color: .gray, radius: 1)
				}

				BatteryIcon(
					monitor: monitor,
					level: CGFloat(monitor.battery_level),
					is_low_power_mode: monitor
						.is_low_power_mode
				).padding(.trailing, 10).id(
					"\(monitor.battery_state)-\(monitor.is_low_power_mode)-\(monitor.battery_level)"
				)

			}.foregroundColor(.black)
		}
	}
}

struct BatteryIcon: View {
	var monitor: BatteryMonitor
	var level: CGFloat
	var is_low_power_mode: Bool

	var body: some View {
		TimelineView(.periodic(from: .now, by: 0.45)) { context in
			ZStack(alignment: .center) {
				battery_shell
				battery_fill(
					displayed_level: animated_level(
						at: context.date))
				charging_symbol
			}
		}
		.frame(width: 28, height: 15)
	}

	private var battery_shell: some View {
		ZStack {
			Rectangle().fill(.gray).frame(width: 28, height: 17)
			Rectangle().fill(.gray).frame(width: 3, height: 11)
				.offset(x: 14)
			Rectangle().fill(.white).frame(width: 26, height: 15)
			Rectangle().fill(.white).frame(width: 2, height: 9)
				.offset(x: 13.5)
			Rectangle()
				.fill(
					shell_gradient([
						0.8, 0.7, 0.5, 0.4, 0.8
					])
				)
				.frame(width: 26, height: 15)
			Rectangle()
				.fill(shell_gradient([0.7, 0.5, 0.4]))
				.frame(width: 2, height: 9)
				.offset(x: 14)
		}
	}

	private func shell_gradient(_ opacities: [Double]) -> LinearGradient
	{
		LinearGradient(
			gradient: Gradient(
				colors: opacities.map { Color.gray.opacity($0) }
			),
			startPoint: .top, endPoint: .bottom
		)
	}

	private func battery_fill(displayed_level: CGFloat) -> some View
	{
		GeometryReader { geometry in
		  let fillWidth = geometry.size.width * displayed_level * 1.0769
		  let bodyWidth = fillWidth < 26 ? fillWidth : 26
		  let capWidth = fillWidth - 27 >= 0 ? fillWidth - 26.4 : 0
		  ZStack(alignment: .bottomLeading) {
		    Rectangle()
		      .fill(.white)
		      .frame(width: bodyWidth, height: geometry.size.height)
		    Rectangle()
		      .fill(battery_palette)
		      .frame(width: bodyWidth, height: geometry.size.height)
		    Rectangle()
		      .fill(.white)
		      .frame(width: capWidth, height: 9)
		      .offset(x: 26, y: -3)
		    Rectangle()
		      .fill(
		        LinearGradient(
		          gradient: Gradient(colors: [
		            .green.opacity(0.5), .green.opacity(0.7), .dark_green.opacity(0.9),
		          ]), startPoint: .top, endPoint: .bottom
		        )
		      )
		      .frame(width: capWidth, height: 9)
		      .offset(x: 26, y: -3)
		  }
		}
		.frame(width: 26, height: 15)
	}

	private var battery_palette: LinearGradient {
		let colors = BatteryPalette(
			level: level, low_power: is_low_power_mode)
		return LinearGradient(
			gradient: Gradient(stops: colors.stops),
			startPoint: .top, endPoint: .bottom
		)
	}

	@ViewBuilder
	private var charging_symbol: some View {
		if monitor.battery_state == .charging {
			Image(systemName: "powerplug.fill")
				.resizable().foregroundColor(.white).frame(
					width: 13, height: 8)
		}
		if monitor.battery_state == .full {
			ZStack {
				Image(systemName: "powerplug.fill")
					.resizable().foregroundColor(
						.black.opacity(0.8)
					).frame(width: 13, height: 8)
			}
		}
	}

	private func animated_level(at date: Date) -> CGFloat
	{
		let base_level = level < 0 ? 0.6 : level.clamped(to: 0 ... 1)
		guard monitor.battery_state == .charging, base_level < 1 else {
			return base_level
		}
		let step = Int(date.timeIntervalSinceReferenceDate / 0.45) % 5
		let phase = CGFloat(step) / 4
		return base_level + (1 - base_level) * phase
	}
}

struct BatteryPalette {
	let base: Color
	let dark: Color
	let deep: Color

	init(level: CGFloat, low_power: Bool)
	{
		if low_power {
			base = .yellow
			dark = .dark_yellow
			deep = .deep_yellow
		} else if level < 0.2 {
			base = .red
			dark = .dark_red
			deep = .deep_red
		} else {
			base = .green
			dark = .dark_green
			deep = .deep_green
		}
	}

	var stops: [Gradient.Stop] {
		[
			.init(color: base, location: 0),
			.init(color: base.opacity(0.5), location: 0.25),
			.init(color: base.opacity(0.7), location: 0.5),
			.init(color: dark.opacity(0.8), location: 0.75),
			.init(color: deep, location: 1)
		]
	}
}

extension Color {
	static let dark_green = Color(red: 0.0, green: 0.3, blue: 0.0)
	static let deep_green = Color(red: 0.0, green: 0.15, blue: 0.0)
	static let dark_red = Color(red: 0.5, green: 0.0, blue: 0.0)
	static let deep_red = Color(red: 0.7, green: 0.0, blue: 0.0)
	static let dark_yellow = Color(red: 0.6, green: 0.5, blue: 0.0)
	static let deep_yellow = Color(red: 0.8, green: 0.7, blue: 0.0)
}

#Preview {
	let vm = MusicPlayerViewModel()

	ContentView().environmentObject(vm)
}
