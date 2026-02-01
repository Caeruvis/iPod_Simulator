//
//  Interaction.swift
//  iPod Simulator
//
//  Created by 杨哲仁 on 2025/7/21.
//

import SwiftUI
import AVFoundation
import MediaPlayer

struct HapticButton<Label: View>: View {
    var action: () -> Void
    var label: () -> Label
    
    @GestureState private var isPressed = false
    
    private let pressFeedback = UIImpactFeedbackGenerator(style: .rigid)
    private let releaseFeedback = UIImpactFeedbackGenerator(style: .medium)
    
    var body: some View {
        label()
            .gesture(
                DragGesture(minimumDistance: 0)
                    .updating($isPressed) { _, state, _ in
                        if !state {
                            pressFeedback.prepare()
                            pressFeedback.impactOccurred()
                        }
                        state = true
                    }
                    .onEnded { _ in
                        releaseFeedback.prepare()
                        releaseFeedback.impactOccurred()
                        action()
                    }
            )
            .contentShape(Rectangle())
    }
}
