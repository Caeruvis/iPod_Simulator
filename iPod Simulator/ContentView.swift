//
//  ContentView.swift
//  Pod Sim
//
//  Created by 杨哲仁 on 2025/5/26.
//

import SwiftUI

struct ContentView: View {
    @State private var selectedDevice: String? = "iPod Classic"
    @StateObject private var vm = MusicPlayerViewModel()
    @StateObject var menuCase = MenuCase()
    @State private var showSettings = false
    
    var body: some View {
        ZStack(alignment: .trailing) {
            // 主界面内容
            VStack {
                HStack {
                    Spacer()
                    Button(action: {
                        withAnimation {
                            showSettings.toggle()
                        }
                    }) {
                        Image(systemName: "gear")
                            .font(.title)
                            .padding()
                    }
                }
                Spacer()
                
                if selectedDevice == "iPod Classic" {
                    iPodClassic()
                        .environmentObject(vm)
                        .environmentObject(menuCase)
                } else {
                    iPodShuffle()
                        .environmentObject(vm)
                }
                
                Spacer()
            }
            
            // 设置菜单
            if showSettings {
                Color.black.opacity(0.3)
                    .ignoresSafeArea()
                    .onTapGesture {
                        withAnimation {
                            showSettings = false
                        }
                    }
                
                // 设置视图
                SettingsView(selectedDevice: $selectedDevice)
                    .frame(width: 250)
                    .frame(maxHeight: .infinity)
                    .background(.dynamicBgdWhite)
                    .transition(.move(edge: .trailing))
                    .zIndex(1)
            }
        }
        .animation(.easeInOut, value: showSettings)
        .onAppear() {
            SpeechHelper.shared.bindViewModel(vm)
        }
    }
}

struct SettingsView: View {
    @Binding var selectedDevice: String?
    
    var allDevices = ["iPod Classic", "iPod Shuffle"]
    
    var body: some View {
        VStack(alignment: .leading) {
            Text("设置")
                .font(.title)
                .foregroundStyle(.dynamicTextBlack)
                .padding()
            Divider()
            
            SingleSelectPicker(title: "选择设备风格", options: allDevices, selectedOption: $selectedDevice)
            
            Spacer()
        }
    }
}

struct SingleSelectPicker: View {
    let title: String
    let options: [String]
    @Binding var selectedOption: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.headline)
                .foregroundStyle(.dynamicTextBlack)
            
            ForEach(options, id: \.self) { option in
                Button(action: {
                    selectedOption = option
                }) {
                    HStack {
                        Image(systemName: selectedOption == option ? "largecircle.fill.circle" : "circle")
                            .foregroundColor(.blue)
                        Text(option)
                            .foregroundStyle(.dynamicTextBlack)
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
    let menuCase = MenuCase()
    
    ContentView()
        .environmentObject(vm)
        .environmentObject(menuCase)
}

