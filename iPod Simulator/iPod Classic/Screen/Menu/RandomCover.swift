//
//  RandomCover.swift
//  iPod Simulator
//
//  Created by 杨哲仁 on 2025/7/26.
//

import SwiftUI

struct RandomCoverView: View {
    @EnvironmentObject var vm: MusicPlayerViewModel
    @State private var currentIndex: Int = 0
    @State private var offset = CGSize.zero
    @State private var timer: Timer?
    
    @State private var velocity = CGSize.zero
    
    var body: some View {
        if vm.songs.isEmpty {
        } else {
            GeometryReader { geo in
                if let artwork = vm.songs.indices.contains(currentIndex) ? vm.songs[currentIndex].artwork : nil {
                    Image(uiImage: artwork)
                        .resizable()
                        .scaledToFill()
                        .frame(width: 216, height: 216)
                        .clipped()
                        .offset(offset)
                        .offset(x: -35)
                        .onAppear {
                            startTimer(containerSize: geo.size)
                            nextRandomCover()
                        }
                        .onDisappear {
                            timer?.invalidate()
                            timer = nil
                        }
                } else {
                    Rectangle()
                        .fill(.silver)
                    
                    Image(systemName: "music.note")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 60, height: 60)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .foregroundColor(.white)
                }
            }
            .mask(
                Rectangle()
                    .frame(width: 144, height: 216)
            )
        }
    }
    
    func nextRandomCover() {
        if !vm.songs.isEmpty {
            currentIndex = Int.random(in: 0..<vm.songs.count)
            
            let velocityRange = Int.random(in: -5..<5)
            velocity = CGSize(width: velocityRange, height: 0)
            offset = .zero
        }
    }
    
    func startTimer(containerSize: CGSize) {
        timer?.invalidate()
        
        var timeSinceLastSwitch: TimeInterval = 0
        let switchInterval: TimeInterval = 2.5
        
        timer = Timer.scheduledTimer(withTimeInterval: 0.02, repeats: true) { _ in
            timeSinceLastSwitch += 0.02
            if timeSinceLastSwitch >= switchInterval {
                timeSinceLastSwitch = 0
                nextRandomCover()
            }

            let delta = CGSize(width: velocity.width * 0.02, height: velocity.height * 0.02)
            var newOffset = CGSize(width: offset.width + delta.width, height: offset.height + delta.height)

            let maxX = (containerSize.width - 0) / 2
            let maxY = (containerSize.height - 0) / 2

            if newOffset.width > maxX {
                newOffset.width = maxX
                velocity.width = -velocity.width
            } else if newOffset.width < -maxX {
                newOffset.width = -maxX
                velocity.width = -velocity.width
            }

            if newOffset.height > maxY {
                newOffset.height = maxY
                velocity.height = -velocity.height
            } else if newOffset.height < -maxY {
                newOffset.height = -maxY
                velocity.height = -velocity.height
            }

            offset = newOffset
        }
    }
}

#Preview {
    let vm = MusicPlayerViewModel()
    
    ContentView()
        .environmentObject(vm)
}
