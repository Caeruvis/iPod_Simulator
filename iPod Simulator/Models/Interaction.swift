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

	@GestureState private var is_pressed = false

	private let press_feedback = UIImpactFeedbackGenerator(style: .rigid)
	private let release_feedback = UIImpactFeedbackGenerator(style: .medium)

	var body: some View {
		label()
			.gesture(
				DragGesture(minimumDistance: 0)
					.updating($is_pressed) { _, state, _ in
						if !state {
							press_feedback.prepare()
							press_feedback
								.impactOccurred()
						}
						state = true
					}
					.onEnded { _ in
						release_feedback.prepare()
						release_feedback.impactOccurred()
						action()
					}
			)
			.contentShape(Rectangle())
	}
}
