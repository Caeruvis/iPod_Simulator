import Foundation

enum RepeatMode: String, CaseIterable {
	case off = "关闭"
	case all = "全部"
	case one = "单曲"

	var next: Self {
		switch self {
		case .off:
			.all
		case .all:
			.one
		case .one:
			.off
		}
	}
}

// Shortcuts used by the three-position switch and the original player.
enum PlaybackMode: CaseIterable {
	case repeat_all, repeat_one, shuffle

	var icon_name: String {
		switch self {
		case .repeat_all:
			"repeat"
		case .repeat_one:
			"repeat.1"
		case .shuffle:
			"shuffle"
		}
	}

	mutating func toggle()
	{
		switch self {
		case .repeat_all:
			self = .repeat_one
		case .repeat_one:
			self = .shuffle
		case .shuffle:
			self = .repeat_all
		}
	}
}

/// A queue records library indices, never titles. The cursor is a position in
/// this queue, so two equal titles (or two occurrences of a track) remain distinct.
struct PlaybackQueue: Equatable {
	var group: TrackGroup
	var cursor: Int
	var upcoming: [Int] = []
	var history: [Int] = []
	var albumOrder: [Int]?

	var index: Int? {
		group.indices.indices.contains(cursor)
			? group.indices[cursor] : nil
	}

	mutating func resetOrder()
	{
		upcoming.removeAll()
		history.removeAll()
	}

	mutating func move(forward: Bool, shuffle: Bool, repeating: RepeatMode)
		-> Bool
	{
		let count = group.indices.count
		guard count > 0 else {
			return false
		}
		if repeating == .one && forward {
			return true
		}
		if let albumOrder {
			return moveInAlbums(
				albumOrder, forward: forward,
				repeating: repeating)
		}
		if shuffle {
			if !forward, let previous = history.popLast() {
				upcoming.append(cursor)
				cursor = previous
				return true
			}
			if forward {
				if upcoming.isEmpty {
					if repeating == .off
						&& history.count >= count - 1 {
						return false
					}
					let visited =
						repeating == .off
						? Set(history + [cursor])
						: [cursor]
					upcoming = group.indices.indices.filter
					{ !visited.contains($0) }.shuffled()
					if repeating != .off {
						upcoming.insert(cursor, at: 0)
					}
				}
				guard let next = upcoming.popLast() else {
					return false
				}
				history.append(cursor)
				if history.count > count {
					history.removeFirst()
				}
				cursor = next
				return true
			}
		}
		let next = cursor + (forward ? 1 : -1)
		if repeating == .off && !group.indices.indices.contains(next) {
			return false
		}
		cursor = (next + count) % count
		return true
	}
}
