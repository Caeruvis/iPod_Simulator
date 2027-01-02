import SwiftUI

struct NanoMemos: View {
	@EnvironmentObject private var vm: MusicPlayerViewModel
	@EnvironmentObject private var memos: VoiceMemos
	@Environment(\.scenePhase) private var phase
	@State private var deletion: VoiceMemos.Memo?

	var body: some View {
		VStack(spacing: 6) {
			Button {
				if memos.recording || memos.playing != nil {
					memos.stop()
				} else {
					memos.record(music: vm)
				}
			} label: {
				if memos.asking {
					ProgressView()
				} else if memos.recording
					|| memos.playing != nil {
					TimelineView(
						.periodic(from: .now, by: 0.25)
					) { _ in
						Label(
							"停止  "
								+ playbackTime(
									memos
										.elapsed
								),
							systemImage: "stop.fill"
						)
						.monospacedDigit()
					}
				} else {
					Label(
						"录音",
						systemImage:
							"record.circle.fill")
				}
			}
			.frame(width: 245, height: 56).disabled(memos.asking)
			.buttonStyle(
				NanoGlassButton(
					tint: Color(
						red: 0.68, green: 0.06,
						blue: 0.035))
			)
			.accessibilityIdentifier("nano.record")
			if let error = memos.error {
				Text(error).font(.iPod(11)).foregroundStyle(
					.orange)
			}
			if memos.files.isEmpty {
				Text("暂无录音").font(.iPod(12)).foregroundStyle(
					.secondary
				).frame(maxHeight: .infinity)
			} else {
				ScrollView {
					LazyVStack(spacing: 3) {
						ForEach(memos.files) { memo in
							HStack(spacing: 4) {
								Button {
									memos
										.play(
											memo,
											music:
												vm
										)
								} label: {
									Label(
										memo
											.date
											.formatted(
												date:
													.numeric,
												time:
													.standard
											),
										systemImage:
											memos
											.playing
											== memo
											.url
											? "stop.fill"
											: "play.fill"
									)
									.font(
										.iPod(
											11
										)
									)
									.lineLimit(
										1
									).frame(
										minHeight:
											42
									)
								}
								Spacer()
								Button(
									role:
										.destructive
								) {
									deletion =
										memo
								} label: {
									Image(
										systemName:
											"trash"
									).frame(
										width:
											42,
										height:
											42
									)
								}
								.accessibilityLabel(
									"删除录音")
							}
							Divider()
						}
					}
				}.disabled(memos.recording || memos.asking)
			}
		}
		.padding(.horizontal, 12).padding(.top, 3)
		.background(alignment: .top) {
			NanoSilverBar().frame(height: 62)
		}
		.alert(
			"删除这条录音？",
			isPresented: Binding(
				get: { deletion != nil },
				set: {
					if !$0 {
						deletion = nil
					}
				}),
			presenting: deletion
		) { memo in
			Button("取消", role: .cancel) {}
			Button("删除", role: .destructive) { memos.delete(memo) }
		}
		.onAppear { memos.reload() }
		.onDisappear { memos.stop() }
		.onChange(of: phase) { _, value in
			if value == .background {
				memos.stop()
			}
		}
		.onChange(of: vm.is_playing) { _, playing in
			if playing {
				memos.stop()
			}
		}
		.onChange(of: vm.current_volume) { _, volume in
			memos.updateVolume(volume)
		}
	}
}
