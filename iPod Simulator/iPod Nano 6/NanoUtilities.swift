import SwiftUI

struct NanoRadio: View {
	@EnvironmentObject private var radio: RadioTuner
	@EnvironmentObject private var vm: MusicPlayerViewModel

	private func frequency(_ value: Int) -> String
	{
		String(format: "%.1f", Double(value) / 10)
	}

	var body: some View {
		VStack(spacing: 7) {
			Text("模拟 FM · 仅播放调频底噪")
				.font(.caption).foregroundStyle(.orange)
			HStack {
				Button {
					radio.tune(radio.frequency - 1)
				} label: {
					Image(systemName: "minus.circle")
				}
				.accessibilityLabel("降低频率")
				Text(frequency(radio.frequency)).font(
					.system(size: 39, weight: .light)
						.monospacedDigit()
				)
				.accessibilityIdentifier("nano.frequency")
				Text("MHz").font(.caption)
				Button {
					radio.tune(radio.frequency + 1)
				} label: {
					Image(systemName: "plus.circle")
				}
				.accessibilityLabel("提高频率")
				.accessibilityIdentifier("nano.radio.up")
			}.font(.title2)
			Slider(
				value: Binding(
					get: { Double(radio.frequency) },
					set: { radio.tune(Int($0.rounded())) }),
				in: 875 ... 1080, step: 1
			).accessibilityLabel("调频")
			HStack {
				Button {
					radio.toggle(player: vm)
				} label: {
					Label(
						radio.playing ? "停止" : "播放",
						systemImage: radio.playing
							? "stop.fill"
							: "play.fill")
				}.accessibilityIdentifier("nano.radio.play")
					.accessibilityValue(
						radio.playing ? "播放中" : "已停止")
				Button(action: radio.favorite) {
					let saved = radio.favorites.contains(
						radio.frequency)
					Label(
						saved ? "已收藏" : "收藏",
						systemImage: saved
							? "star.fill" : "star")
				}.accessibilityIdentifier("nano.radio.save")
					.accessibilityValue(
						radio.favorites.contains(
							radio.frequency)
							? "已收藏" : "未收藏")
			}.buttonStyle(.bordered)
			if let error = radio.error {
				Text(error).font(.caption).foregroundStyle(
					.orange)
			} else if radio.favorites.isEmpty {
				Text("暂无收藏频率").font(.caption).foregroundStyle(
					.secondary
				).frame(height: 36)
			} else {
				ScrollView(.horizontal) {
					HStack {
						ForEach(
							radio.favorites,
							id: \.self
						) { value in
							Button(frequency(value))
							{ radio.tune(value) }
							.buttonStyle(.bordered)
							.font(.caption)
						}
					}
				}.frame(height: 36)
			}
		}
		.padding(.horizontal, 14)
		.onDisappear { radio.stop() }
		.onChange(of: vm.is_playing) { _, playing in
			if playing {
				radio.stop()
			}
		}
		.onChange(of: vm.current_volume) { _, volume in
			radio.updateVolume(volume)
		}
	}
}

struct NanoFitness: View {
	@EnvironmentObject private var log: FitnessLog
	@EnvironmentObject private var nano: NanoState
	@Environment(\.scenePhase) private var phase

	var body: some View {
		VStack(spacing: 6) {
			switch log.access {
			case .ready:
				walk
			case .waiting:
				ProgressView("正在读取步数…")
			case .idle:
				message("查看今日步数和运动记录", action: "允许读取运动数据")
			case .denied:
				message("运动数据不可用，请在系统设置中允许访问。")
			case .unavailable:
				message("此设备不支持计步，运动数据不可用。")
			case .failed:
				message("暂时无法读取步数", action: "重试")
			}
			Button("运动记录  ›") { nano.open(.history) }
				.accessibilityIdentifier("nano.fitness.history")
				.font(.footnote).frame(height: 29)
		}
		.padding(.horizontal, 10)
		.onAppear { log.refresh() }
		.onDisappear { log.stopUpdates() }
		.onReceive(
			NotificationCenter.default.publisher(
				for: .NSCalendarDayChanged)
		) { _ in log.refresh() }
		.onChange(of: phase) { _, phase in
			if phase == .active && log.access != .waiting {
				log.refresh()
			}
		}
	}

	private func message(_ text: String, action: String? = nil) -> some View
	{
		VStack(spacing: 12) {
			Image(systemName: "figure.walk").font(.largeTitle)
				.foregroundStyle(.green)
			Text(text).font(.subheadline).multilineTextAlignment(
				.center)
			if let action {
				Button(action) { log.refresh(request: true) }
					.buttonStyle(.bordered)
			}
		}.frame(height: 166)
	}

	private var walk: some View {
		VStack(spacing: 6) {
			Text("今日 \(log.steps) 步").font(.title2.bold())
				.foregroundStyle(.green)
			TimelineView(.periodic(from: .now, by: 1)) { tick in
				let current = log.current(at: tick.date)
				Text(
					"\(playbackTime(current?.duration ?? 0))  ·  约 \(Int((current?.kilocalories ?? 0).rounded())) 千卡"
				)
				.monospacedDigit()
			}
			Stepper(
				"体重  \(log.weight) kg", value: $log.weight,
				in: 20 ... 250
			)
			.font(.caption).disabled(log.started != nil)
			Text("按中速步行和计时长度估算").font(.caption2).foregroundStyle(
				.secondary)
			Button(log.started == nil ? "开始步行" : "结束并保存") {
				log.toggle(at: .now)
			}
			.buttonStyle(.bordered).tint(.green)
		}
	}
}

struct NanoHistory: View {
	@EnvironmentObject private var log: FitnessLog

	var body: some View {
		if log.records.isEmpty {
			Text("暂无运动记录").foregroundStyle(.secondary)
		} else {
			ScrollView {
				LazyVStack(spacing: 10) {
					ForEach(log.records) { record in
						VStack(
							alignment: .leading,
							spacing: 3
						) {
							Text(
								record.date,
								format:
									.dateTime
									.month()
									.day()
									.hour()
									.minute()
							)
							.font(.caption)
							.foregroundStyle(
								.secondary)
							Text(
								"\(record.steps) 步 · \(playbackTime(record.duration)) · 约 \(Int(record.kilocalories.rounded())) 千卡"
							)
							.font(.subheadline)
						}.frame(
							maxWidth: .infinity,
							alignment: .leading)
						Divider()
					}
				}.padding(10)
			}
		}
	}
}
