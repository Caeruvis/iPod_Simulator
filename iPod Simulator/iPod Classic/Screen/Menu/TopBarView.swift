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

    let currentMenuTitle: String

    var body: some View {
        ZStack {
            LinearGradient(colors: [.white, .gray.opacity(0.4), .gray], startPoint: .top, endPoint: .bottom)
                .frame(height: 24)
            
            HStack {
                Text(currentMenuTitle)
                    .font(.custom("MyriadPro-Regular",size: 15))
                    .padding(.leading, 5)
                
                Spacer()
                
                if !vm.isPlaying {
                    Image(systemName: "play.fill")
                        .overlay(
                            LinearGradient(
                                colors: [.blue, .skyblue.opacity(0.9), .blue],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .mask(Image(systemName: "play.fill"))
                        .shadow(color: .gray, radius: 1)
                } else {
                    Image(systemName: "pause.fill")
                        .overlay(
                            LinearGradient(
                                colors: [.blue, .skyblue.opacity(1), .blue],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .mask(Image(systemName: "pause.fill"))
                        .shadow(color: .gray, radius: 1)
                }
                
                BatteryIcon(monitor: monitor, level: CGFloat(monitor.batteryLevel), isLowPowerMode: monitor.isLowPowerMode)
                    .padding(.trailing, 10)
                    .id("\(monitor.batteryState)-\(monitor.isLowPowerMode)-\(monitor.batteryLevel)")
                
            }
            .foregroundColor(.black)
        }
    }
}

struct BatteryIcon: View {
    var monitor: BatteryMonitor
    var level: CGFloat
    var isLowPowerMode: Bool
    
//    var level: CGFloat = 0.96
    
    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.45)) { context in
            let displayedLevel = animatedLevel(at: context.date)

            ZStack(alignment: .center) {
            Rectangle()
                .fill(.gray)
                .frame(width: 28, height: 17)
            
            Rectangle()
                .fill(.gray)
                .frame(width: 3, height: 11)
                .offset(x: 14)
            
            Rectangle()
                .fill(Color.white)
                .frame(width: 26, height: 15)
            
            Rectangle()
                .fill(.white)
                .frame(width: 2, height: 9)
                .offset(x: 13.5)
            
            Rectangle()
                .fill(
                    LinearGradient(
                        gradient:
                            Gradient(colors: [Color.gray.opacity(0.8), Color.gray.opacity(0.7), Color.gray.opacity(0.5), Color.gray.opacity(0.4), Color.gray.opacity(0.8)]),
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .frame(width: 26, height: 15)
            
            Rectangle()
                .fill(LinearGradient(
                    gradient:
                        Gradient(colors: [Color.gray.opacity(0.7), Color.gray.opacity(0.5), Color.gray.opacity(0.4)]),
                    startPoint: .top,
                    endPoint: .bottom
                ))
                .frame(width: 2, height: 9)
                .offset(x: 14)
            
            GeometryReader { geo in
                let width = geo.size.width * displayedLevel
                
                ZStack(alignment: .bottomLeading) {
                    Rectangle()
                        .fill(Color.white)
                        .frame(width: width * 1.0769 < 26 ? width * 1.0769 : 26, height: geo.size.height)
                    
                    Rectangle()
                        .fill(
                            LinearGradient(
                                gradient: Gradient(stops: [
                                    .init(color: isLowPowerMode ? Color.yellow : (level < 0.2 ? Color.red : Color.green), location: 0.0),
                                    .init(color: isLowPowerMode ? Color.yellow.opacity(0.5) : (level < 0.2 ? Color.red.opacity(0.5) : Color.green.opacity(0.5)), location: 0.25),
                                    .init(color: isLowPowerMode ? Color.yellow.opacity(0.7) : (level < 0.2 ? Color.red.opacity(0.7) : Color.green.opacity(0.7)), location: 0.5),
                                    .init(color: isLowPowerMode ? Color.darkYellow.opacity(0.8) : (level < 0.2 ? Color.darkRed.opacity(0.8) : Color.darkGreen.opacity(0.8)), location: 0.75),
                                    .init(color: isLowPowerMode ? Color.deepYellow : (level < 0.2 ? Color.deepRed : Color.deepGreen), location: 1.0),
                                ]),
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .frame(width: width * 1.0769 < 26 ? width * 1.0769 : 26, height: geo.size.height)
                    
                    Rectangle()
                        .fill(.white)
                        .frame(width: width * 1.0769 - 27 >= 0 ? width * 1.0769 - 26.4 : 0, height: 9)
                        .offset(x: 26, y: -3)
                    
                    Rectangle()
                        .fill(
                            LinearGradient(
                                gradient:
                                    Gradient(colors: [
                                        Color.green.opacity(0.5),
                                        Color.green.opacity(0.7),
                                        Color.darkGreen.opacity(0.9)
                                    ]),
                                startPoint: .top,
                                endPoint: .bottom
                            ))
                        .frame(width: width * 1.0769 - 27 >= 0 ? width * 1.0769 - 26.4 : 0, height: 9)
                        .offset(x: 26, y: -3)
                }
            }
            .frame(width: 26, height: 15)
            
            if monitor.batteryState == .charging {
                Image(systemName: "powerplug.fill")
                    .resizable()
                    .foregroundColor(.white)
                    .frame(width: 13, height: 8)
            }
            
            if monitor.batteryState == .full {
                ZStack {
                    Image(systemName: "powerplug.fill")
                        .resizable()
                        .foregroundColor(.black.opacity(0.8))
                        .frame(width: 13, height: 8)
                }
            }
            }
        }
        .frame(width: 28, height: 15)
    }

    private func animatedLevel(at date: Date) -> CGFloat {
        let baseLevel = level < 0 ? 0.6 : level.clamped(to: 0...1)
        guard monitor.batteryState == .charging, baseLevel < 1 else {
            return baseLevel
        }

        let step = Int(date.timeIntervalSinceReferenceDate / 0.45) % 5
        let phase = CGFloat(step) / 4
        return baseLevel + (1 - baseLevel) * phase
    }
}

extension Color {
    static let darkGreen = Color(red: 0.0, green: 0.3, blue: 0.0)
    static let deepGreen = Color(red: 0.0, green: 0.15, blue: 0.0)
    static let darkRed = Color(red: 0.5, green: 0.0, blue: 0.0)
    static let deepRed = Color(red: 0.7, green: 0.0, blue: 0.0)
    static let darkYellow = Color(red: 0.6, green: 0.5, blue: 0.0)
    static let deepYellow = Color(red: 0.8, green: 0.7, blue: 0.0)
}

#Preview {
    let vm = MusicPlayerViewModel()
    
    ContentView()
        .environmentObject(vm)
}
