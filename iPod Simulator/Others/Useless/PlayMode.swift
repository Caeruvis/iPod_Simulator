//
//  PlayMode.swift
//  iPod Simulator
//
//  Created by 杨哲仁 on 2025/9/9.
//

/*
import Foundation

enum PlaybackMode {
    case repeatAll
    case repeatOne
    case shuffle
}

struct PlaybackModeManager {
    var mode: PlaybackMode = .repeatAll
    
    func nextIndex(current: Int, total: Int) -> Int {
        switch mode {
        case .repeatAll:
            return (current + 1) % total
        case .repeatOne:
            return current
        case .shuffle:
            return Int.random(in: 0..<total)
        }
    }
    
    func previousIndex(current: Int, total: Int) -> Int {
        switch mode {
        case .repeatAll:
            return (current - 1 + total) % total
        case .repeatOne:
            return current
        case .shuffle:
            return Int.random(in: 0..<total)
        }
    }
}
*/
