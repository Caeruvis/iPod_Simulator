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
    let containerWid: Int = 20
    
    @State private var textWidth: CGFloat = 0
    @State private var charWidth: CGFloat = 0
    @State private var containerWidth: CGFloat = 10

    var body: some View {
        GeometryReader { geo in
            let containerW = geo.size.width
            
            TimelineView(.animation) { timeline in
                let now = timeline.date.timeIntervalSinceReferenceDate

                let spacing: CGFloat = 30
                let fadeWidth = charWidth * 3
                let scrollDistance = textWidth + spacing
                let scrollDuration = scrollDistance / speed
                let cycleDuration = scrollDuration + delay
                
                let cyclePosition = now.truncatingRemainder(dividingBy: cycleDuration)
                
                let needScrolling: Bool = {
                    if text.containsCJK {
                        return text.count > 7
                    } else {
                        return text.utf16.count > containerWid
                    }
                }()
                
                let isScrolling = cyclePosition < scrollDuration
                
                let offset: CGFloat = (isScrolling && needScrolling)
                    ? -CGFloat(cyclePosition) * speed
                    : 0
                
                let gradientStops: [Gradient.Stop] = {
                    if !needScrolling {
                        return [
                            .init(color: .black, location: 0),
                            .init(color: .black, location: 1)
                        ]
                    }
                    
                    if isScrolling {
                        return [
                            .init(color: .clear, location: 0.0),
                            .init(color: .black, location: fadeWidth / containerW),
                            .init(color: .black, location: 1 - fadeWidth / containerW),
                            .init(color: .clear, location: 1.0),
                        ]
                    } else {
                        return [
                            .init(color: .black, location: 0.0),
                            .init(color: .black, location: 1 - fadeWidth / containerW),
                            .init(color: .clear, location: 1.0),
                        ]
                    }
                }()
                
                Group {
                    if !needScrolling {
                        HStack {
                            Text(text)
                                .font(font)
                                .lineLimit(1)
                                .fixedSize()
                        }
                    } else {
                        HStack(spacing: spacing) {
                            Text(text)
                                .font(font)
                                .lineLimit(1)
                                .fixedSize()
                                .background(
                                    GeometryReader { geo in
                                        Color.clear
                                            .onAppear {
                                                textWidth = geo.size.width
                                            }
                                    }
                                )
                            Text(text)
                                .font(font)
                                .lineLimit(1)
                                .fixedSize()
                        }
                        .offset(x: offset)
                        .frame(width: containerW, alignment: .leading)
                        .background(
                            GeometryReader { textGeo in
                                Color.clear
                                    .onAppear {
                                        textWidth = textGeo.size.width / 2
                                        containerWidth = containerW
                                    }
                            }
                        )
                        .background(
                            GeometryReader { charGeo in
                                Color.clear
                                    .onAppear {
                                        charWidth = charGeo.size.width / CGFloat(text.count)
                                    }
                            }
                        )
                        .mask(
                            LinearGradient(
                                gradient: Gradient(stops: gradientStops),
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                    }
                }
            }
        }
        .frame(height: 30)
        .clipped()
    }
}

struct MarqueeTest: View {
    var body: some View {
        VStack(spacing: 20) {
            Text("正在播放")
                .font(.title2)
            
            MarqueeText(
                text: "大地の閾を探して -Looking for Edge of Ground-"
            )
            .frame(height: 30)
            .padding(.horizontal, 20)
        }
        .padding()
    }
}

extension String {
    var containsCJK: Bool {
        return self.unicodeScalars.contains { scalar in
            switch scalar.value {
            case 0x4E00...0x9FFF,     // 中日韩统一表意文字
                 0x3400...0x4DBF,     // 中日韩扩展A
                 0xF900...0xFAFF,     // 中日韩兼容表意文字
                 0x3040...0x309F,     // 日文平假名
                 0x30A0...0x30FF:     // 日文片假名
                return true
            default:
                return false
            }
        }
    }
}

#Preview {
    let vm = MusicPlayerViewModel()
    
    ContentView()
        .environmentObject(vm)
}
