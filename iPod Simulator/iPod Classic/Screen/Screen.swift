//
//  Screen.swift
//  iPod Simulator
//
//  Created by 杨哲仁 on 2025/6/30.
//

import SwiftUI

// iPod Classic屏幕部分
struct Screen: View {
    @State private var spacing: CGFloat = 0
    @State private var rotation: CGFloat = .zero
    @State private var enableReflection: Bool = false
    
    var body: some View {
        ZStack {
            // 屏幕边框
            RoundedRectangle(cornerSize: CGSize(width: 10, height: 10))
                .foregroundStyle(.black)
                .frame(width: 294.4, height: 220.8)
            RoundedRectangle(cornerSize: CGSize(width: 8, height: 8))
                .frame(width: 288, height: 216)
                .foregroundStyle(.white)
            
            // 菜单
            MainMenuView()
//            AnimatedMenuView()
                .frame(height: 125)
                .frame(height: UIScreen.main.bounds.height/4)
                .mask(
                    RoundedRectangle(cornerSize: CGSize(width: 8, height: 8))
                        .frame(width: 288, height: 216)
                        .foregroundStyle(.white)
                )
                
        }
    }
}

#Preview {
    let vm = MusicPlayerViewModel()
    
    ContentView()
        .environmentObject(vm)
}

