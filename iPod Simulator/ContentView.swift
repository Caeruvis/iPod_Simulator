//
//  ContentView.swift
//  Pod Sim
//
//  Created by 杨哲仁 on 2025/5/26.
//

import SwiftUI

struct ContentView: View {
	@State private var selected_device: String? = "iPod Classic"
	@StateObject private var vm = MusicPlayerViewModel()
	@StateObject var menu_case = MenuCase()
	@State private var show_settings = false

	var body: some View {
		ZStack(alignment: .trailing) {
			// 主界面内容
			VStack {
				HStack {
					Spacer()
					Button(action: {
						withAnimation {
							show_settings.toggle()
						}
					}) {
						Image(systemName: "gear")
							.font(.title)
							.padding()
					}
				}
				Spacer()

				if selected_device == "iPod Classic" {
					iPodClassic()
						.environmentObject(vm)
						.environmentObject(menu_case)
				} else {
					iPodShuffle()
						.environmentObject(vm)
				}

				Spacer()
			}

			// 设置菜单
			if show_settings {
				Color.black.opacity(0.3)
					.ignoresSafeArea()
					.onTapGesture {
						withAnimation {
							show_settings = false
						}
					}

				// 设置视图
				SettingsView(selected_device: $selected_device)
					.frame(width: 250)
					.frame(maxHeight: .infinity)
					.background(.dynamicBgdWhite)
					.transition(.move(edge: .trailing))
					.zIndex(1)
			}
		}
		.animation(.easeInOut, value: show_settings)
		.onAppear() {
			SpeechHelper.shared.bind_view_model(vm)
		}
	}
}

struct SettingsView: View {
	@Binding var selected_device: String?

	var all_devices = ["iPod Classic", "iPod Shuffle"]

	var body: some View {
		VStack(alignment: .leading) {
			Text("设置")
				.font(.title)
				.foregroundStyle(.dynamicTextBlack)
				.padding()
			Divider()

			SingleSelectPicker(
				title: "选择设备风格", options: all_devices,
				selected_option: $selected_device)

			Spacer()
		}
	}
}

struct SingleSelectPicker: View {
	let title: String
	let options: [String]
	@Binding var selected_option: String?

	var body: some View {
		VStack(alignment: .leading, spacing: 8) {
			Text(title)
				.font(.headline)
				.foregroundStyle(.dynamicTextBlack)

			ForEach(options, id: \.self) { option in
				Button(action: {
					selected_option = option
				}) {
					HStack {
						Image(
							systemName:
								selected_option
								== option
								? "largecircle.fill.circle"
								: "circle"
						)
						.foregroundColor(.blue)
						Text(option)
							.foregroundStyle(
								.dynamicTextBlack
							)
						Spacer()
					}
					.padding(.vertical, 4)
				}
				.buttonStyle(PlainButtonStyle())
			}
		}
		.padding()

	}
}

#Preview {
	let vm = MusicPlayerViewModel()
	let menu_case = MenuCase()

	ContentView()
		.environmentObject(vm)
		.environmentObject(menu_case)
}
