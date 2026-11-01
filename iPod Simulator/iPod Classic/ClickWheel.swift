//
//  ClickWheel.swift
//  iPod Simulator
//
//  Created by 杨哲仁 on 2025/7/3.
//

import SwiftUI
import AVFoundation
import MediaPlayer

struct ClickWheel: View {
	@EnvironmentObject var vm: MusicPlayerViewModel
	@EnvironmentObject var serial: Index
	@EnvironmentObject var menu_case: MenuCase
	@EnvironmentObject var menu_controller: MenuController
	@EnvironmentObject var menu_button: MenuButton
	@GestureState private var is_pressed = false
	@State private var did_trigger_down = false
	@State private var rotation = WheelRotation()
	var on_rotate: ((Int) -> Void)? = nil
	private let feedback_generator = UIImpactFeedbackGenerator(
		style: .light)

	var body: some View {
		if vm.songs.isEmpty {
			ProgressView("正在载入...").task { vm.load_songs() }
		} else {
			ZStack {
				rotation_surface
				center_button
				transport_controls
			}
		}
	}

	private var rotation_surface: some View {
		GeometryReader { geometry in
		  Circle()
		    .frame(width: geometry.size.width, height: geometry.size.width)
		    .foregroundColor(.white)
		    .gesture(
		      DragGesture()
		        .onChanged { value in
		          update_rotation(location: value.location, diameter: geometry.size.width)
		        }
		        .onEnded { _ in rotation.reset() }
		    )
		}
		.frame(width: 230, height: 230)
		.shadow(color: .gray, radius: 1)
	}

	private func update_rotation(location: CGPoint, diameter: CGFloat)
	{
		let step = rotation.update(
			location: location, diameter: diameter)
		if step.haptic {
			feedback_generator.impactOccurred()
		}
		if let direction = step.direction {
			AudioServicesPlaySystemSound(1104)
			on_rotate?(direction)
		}
	}

	private var center_button: some View {
		Circle()
			.fill(Color(.silver))
			.frame(width: 90, height: 90)
			.overlay(Group { center_highlight })
			.animation(
				.easeInOut(duration: 0.15), value: is_pressed
			)
			.gesture(
				DragGesture(minimumDistance: 0)
					.updating($is_pressed) { _, state, _ in
						if !state {
							feedback_generator
								.prepare()
							feedback_generator
								.impactOccurred()
							did_trigger_down = true
						}
						state = true
					}
					.onEnded { _ in
						feedback_generator.prepare()
						feedback_generator
							.impactOccurred()
						did_trigger_down = false
						menu_controller.handle_tap()
					}
			)
	}

	@ViewBuilder
	private var center_highlight: some View {
		if is_pressed {
			center_shadow(
				color: .white.opacity(0.5), offset: -2,
				colors: [.clear, .button])
			center_shadow(
				color: .black.opacity(0.2), offset: 2,
				colors: [.button, .clear])
		} else {
			Circle().fill(Color(.silver)).frame(
				width: 90, height: 90)
		}
	}

	private func center_shadow(
		color: Color, offset: CGFloat, colors: [Color]
	) -> some View
	{
		Circle()
			.stroke(color, lineWidth: 4)
			.blur(radius: 4)
			.offset(x: offset, y: offset)
			.mask(
				Circle().fill(
					LinearGradient(
						gradient: Gradient(
							colors: colors),
						startPoint: .topLeading,
						endPoint: .bottomTrailing
					)
				)
			)
	}

	private var transport_controls: some View {
		VStack(spacing: 60) {
			HapticButton(action: { menu_button.handle_tap() }) {
				Text("MENU")
					.foregroundStyle(.button)
					.font(
						.custom(
							"MyriadPro-Regular",
							size: 15)
					)
					.padding(10)
					.background(Color.clear)
			}
			HStack(spacing: 140) {
				HapticButton(action: vm.previous_song) {
					transport_icon("backward.end.alt.fill")
				}
				.contentShape(Rectangle())
				HapticButton(action: vm.next_song) {
					transport_icon("forward.end.alt.fill")
				}
				.contentShape(Rectangle())
			}
			HapticButton(action: vm.play_pause) {
				transport_icon("playpause.fill")
			}
			.contentShape(Circle())
		}
	}

	private func transport_icon(_ name: String) -> some View
	{
		Image(systemName: name)
			.font(.system(size: 15))
			.foregroundStyle(.button)
			.padding(10)
			.background(Color.clear)
	}
}

#Preview {
	let vm = MusicPlayerViewModel()
	ContentView().environmentObject(vm)
}
