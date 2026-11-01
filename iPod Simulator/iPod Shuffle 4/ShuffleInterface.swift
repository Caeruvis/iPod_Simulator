//
//  ShuffleInterface.swift
//  iPod Simulator
//
//  Created by 杨哲仁 on 2025/6/17.
//

import SwiftUI
import MediaPlayer
import UIKit
import AVFoundation

enum PlayMode: CaseIterable {
	case repeat_all, repeat_one, shuffle

	var icon_name: String {
		switch self {
		case .repeat_all:
			return "repeat"
		case .repeat_one:
			return "repeat.1"
		case .shuffle:
			return "shuffle"
		}
	}

	var sound_name: String {
		switch self {
		case .repeat_all:
			return "repeatMode"
		case .repeat_one:
			return "repeatOneMode"
		case .shuffle:
			return "shuffleMode"
		}
	}
}

struct iPodShuffle: View {
	@EnvironmentObject var vm: MusicPlayerViewModel
	@StateObject private var monitor = BatteryMonitor()
	@StateObject var notice = BatteryNotice()
	@State private var selected_mode: Int = 2
	@State private var previous_mode: Int = 2
	@State private var is_pressed = false
	@State private var is_playpause_pressed = false
	@State private var suppress_tap = false
	@State private var tap_count = 0
	@State private var timer: Timer?
	@State private var is_long_pressing = false
	@State private var is_locked = false
	@State private var audio_player: AVAudioPlayer?
	@State private var is_first_appear = true
	@GestureState private var is_pressing = false

	private let press_feedback = UIImpactFeedbackGenerator(style: .rigid)
	private let release_feedback = UIImpactFeedbackGenerator(style: .medium)
	let feedback_generator = UIImpactFeedbackGenerator(style: .rigid)
	let volume_controller = VolumeController()
	let sound_player = SoundPlayer()

	var body: some View {
		ZStack {
			mode_controls
			device_shell
		}
	}

	private var mode_controls: some View {
		HStack(spacing: 0) {
			voice_button
			mode_picker
		}
		.onAppear { notice.is_active = selected_mode != 2 }
		.onDisappear { notice.is_active = false }
		.offset(x: 100, y: -187.5)
	}

	private var voice_button: some View {
		HapticButton(action: {
			guard !is_locked else {
				return
			}
		}) {
			Image(systemName: "message")
				.font(.system(size: 12))
				.frame(width: 28, height: 28)
				.background(Color(UIColor.systemGray5))
				.clipShape(Circle())
		}
		.simultaneousGesture(
			LongPressGesture(minimumDuration: 0.5)
				.onEnded { _ in begin_voice_long_press() }
		)
		.simultaneousGesture(
			TapGesture().onEnded { handle_voice_tap() }
		)
		.onLongPressGesture(
			minimumDuration: 0, pressing: { is_pressed = $0 },
			perform: {}
		)
	}

	private var mode_picker: some View {
		Picker("", selection: $selected_mode) {
			Image(systemName: "shuffle").tag(0).font(
				.system(size: 10))
			Image(systemName: "repeat").tag(1).font(
				.system(size: 10))
			Text("OFF").tag(2).font(
				.custom("MyriadPro-Regular", size: 10))
		}
		.frame(width: 100, height: 28)
		.pickerStyle(.segmented)
		.padding()
		.onChange(of: selected_mode) { update_mode($0) }
	}

	private var device_shell: some View {
		VStack(spacing: 0) {
			top_switches
			ZStack {
				case_surface
				wheel_surface
				volume_button(increasing: true).offset(y: -105)
				track_button(forward: false).offset(x: -105)
				playback_button
				track_button(forward: true).offset(x: 105)
				volume_button(increasing: false).offset(y: 105)
			}
		}
		.frame(width: 375, height: 375)
	}

	private var top_switches: some View {
		HStack(spacing: 0) {
			switch_surface
				.offset(y: is_pressed ? 3 : 0)
				.animation(
					.easeInOut(duration: 0.1),
					value: is_pressed
				)
				.offset(x: 50)
			switch_surface
				.offset(x: 90 + CGFloat(selected_mode) * 20)
				.animation(
					.easeInOut(duration: 0.2),
					value: selected_mode)
		}
	}

	private var switch_surface: some View {
		Rectangle()
			.fill(
				LinearGradient(
					gradient: Gradient(stops: [
						.init(
							color: .silver,
							location: 0),
						.init(
							color: .white,
							location: 0.48),
						.init(
							color: .white,
							location: 0.52),
						.init(
							color: .silver,
							location: 1)
					]), startPoint: .leading,
					endPoint: .trailing
				)
			)
			.frame(width: 25, height: 5)
	}

	private var case_surface: some View {
		Rectangle()
			.fill(
				LinearGradient(
					gradient: Gradient(stops: [
						.init(
							color: .gray,
							location: 0),
						.init(
							color: .silver,
							location: 0.08),
						.init(
							color: .silver,
							location: 0.92),
						.init(
							color: .gray,
							location: 1)
					]), startPoint: .leading,
					endPoint: .trailing
				)
			)
			.frame(width: 327, height: 300)
			.shadow(radius: 5, x: 0, y: 0)
	}

	private var wheel_surface: some View {
		ZStack {
			Circle().stroke(Color.black, lineWidth: 60)
			wheel_highlight(from: .topLeading, to: .bottomTrailing)
			wheel_highlight(from: .bottomTrailing, to: .topLeading)
		}
		.frame(width: 200, height: 200)
	}

	private func wheel_highlight(from start: UnitPoint, to end: UnitPoint)
		-> some View
	{
		Circle()
			.stroke(
				LinearGradient(
					gradient: Gradient(colors: [
						.white.opacity(0.5),
						.gray.opacity(0)
					]),
					startPoint: start, endPoint: end
				), lineWidth: 10
			)
			.blur(radius: 10)
	}

	private func volume_button(increasing: Bool) -> some View
	{
		HapticButton(action: { change_volume(increasing: increasing) })
		{
			Image(systemName: increasing ? "plus" : "minus")
				.font(.system(size: 24))
				.bold()
				.foregroundColor(.white)
				.padding(10)
		}
	}

	private func track_button(forward: Bool) -> some View
	{
		HapticButton(action: { change_track(forward: forward) }) {
			Image(
				systemName: forward
					? "forward.end.alt.fill"
					: "backward.end.alt.fill"
			)
			.font(.system(size: 24))
			.foregroundColor(.white)
			.padding(10)
		}
	}

	private var playback_button: some View {
		ZStack {
			Circle().foregroundStyle(.silver).frame(width: 160)
			Image(systemName: "playpause.fill")
				.font(.system(size: 24)).foregroundColor(.black)
				.padding(10)
		}
		.simultaneousGesture(
			LongPressGesture(minimumDuration: 2).onEnded { _ in
				toggle_lock()
			}
		)
		.onTapGesture { toggle_playback() }
		.simultaneousGesture(
			DragGesture(minimumDistance: 0)
				.updating($is_pressing) { _, state, _ in
					if !state {
						press_feedback.prepare()
						press_feedback.impactOccurred()
					}
					state = true
				}
				.onEnded { _ in
					release_feedback.prepare()
					release_feedback.impactOccurred()
				}
		)
	}

	private var controls_enabled: Bool { selected_mode != 2 && !is_locked }

	private func begin_voice_long_press()
	{
		guard controls_enabled else {
			return
		}
		suppress_tap = true
		handle_long_press()
		DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
			suppress_tap = false
		}
	}

	private func handle_voice_tap()
	{
		guard controls_enabled, !suppress_tap else {
			return
		}
		handle_tap()
	}

	private func update_mode(_ mode: Int)
	{
		if previous_mode != 2 {
			play_sound(for: mode)
			notice.is_active = true
		}
		previous_mode = mode
		switch mode {
		case 0:
			vm.playback_mode = .shuffle
		case 1:
			vm.playback_mode = .repeat_all
		case 2:
			vm.fade_out_and_stop()
			vm.restore_music_volume()
		default:
			break
		}
	}

	private func change_volume(increasing: Bool)
	{
		guard controls_enabled else {
			return
		}
		if increasing {
			volume_controller.increase_volume()
		} else {
			volume_controller.decrease_volume()
		}
		if !vm.is_playing {
			play_prompt(named: "sn00")
		}
	}

	private func change_track(forward: Bool)
	{
		guard controls_enabled else {
			return
		}
		if forward {
			vm.next_song()
		} else {
			vm.previous_song()
		}
		if SpeechHelper.shared.is_speaking_info {
			announce_current_song()
		}
	}

	private func toggle_playback()
	{
		guard controls_enabled, !is_long_pressing else {
			return
		}
		vm.play_pause()
	}

	private func toggle_lock()
	{
		is_long_pressing = true
		is_locked.toggle()
		vm.duck_music_volume()
		play_prompt(
			named: is_locked ? "sn07" : "sn06",
			restoring_volume: true)
		DispatchQueue.main.asyncAfter(deadline: .now() + 0.0) {
			is_long_pressing = false
		}
	}

	private func announce_current_song()
	{
		guard let song = vm.current_song else {
			return
		}
		SpeechHelper.shared.speak("\(song.name),\(song.artist)")
	}

	private func play_prompt(
		named name: String, restoring_volume: Bool = false
	)
	{
		guard
			let url = Bundle.main.url(
				forResource: name, withExtension: "wav")
		else {
			if restoring_volume {
				vm.restore_music_volume()
			}
			return
		}
		do {
			audio_player = try AVAudioPlayer(contentsOf: url)
			audio_player?.prepareToPlay()
			audio_player?.play()
			if restoring_volume {
				DispatchQueue.main.asyncAfter(
					deadline: .now()
						+ (audio_player?.duration ?? 1)
				) {
					vm.restore_music_volume()
				}
			}
		} catch {
			if restoring_volume {
				vm.restore_music_volume()
			}
		}
	}

	func handle_tap()
	{
		tap_count += 1

		timer?.invalidate()
		timer = Timer.scheduledTimer(
			withTimeInterval: 0.5, repeats: false
		) { _ in
			perform_tap_action(for: tap_count)
			tap_count = 0
		}
	}

	func handle_long_press()
	{
		is_long_pressing = true
		tap_count = 0
		timer?.invalidate()

		if let url = Bundle.main.url(
			forResource: "sn01", withExtension: "wav") {
			do {
				vm.player = try AVAudioPlayer(contentsOf: url)
				vm.player?.prepareToPlay()
				vm.player?.play()
			} catch {}
		}

		SpeechHelper.shared.speak("所有歌曲")
		DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
			is_long_pressing = false
		}
	}

	func play_long_press_sound()
	{
		DispatchQueue.global().async {
			if let url = Bundle.main.url(
				forResource: "sn01", withExtension: "wav") {
				if let player = try? AVAudioPlayer(
					contentsOf: url) {
					DispatchQueue.main.async {
						vm.player = player
					}
					player.play()
				}
			}
		}
	}

	func perform_tap_action(for count: Int)
	{
		switch count {
		case 1:
			announce_current_song()
		case 2:
			DispatchQueue.main.async {
				UIDevice.current.isBatteryMonitoringEnabled =
					true

				let battery = UIDevice.current.batteryLevel
				let level: String = {
					switch battery {
					case 0.75 ... 1.0:
						return "满"
					case 0.5 ..< 0.75:
						return "百分之七十五"
					case 0.25 ..< 0.5:
						return "百分之五十"
					case 0.0 ..< 0.25:
						return "低"
					case ..<0:  // battery == -1.0 时
						return "无法获取电量"
					default:
						return "未知"
					}
				}()
				SpeechHelper.shared.speak("电池电量\(level)")
			}
		default:
			break
		}
	}

	func play_sound(for mode: Int)
	{
		guard
			let filename: String = {
				switch mode {
				case 0:
					return "sn02"
				case 1:
					return "sn03"
				default:
					return nil
				}
			}()
		else {
			return
		}

		vm.duck_music_volume()

		play_prompt(named: filename, restoring_volume: true)
	}
}

#Preview {
	let vm = MusicPlayerViewModel()

	ContentView().environmentObject(vm)
}
