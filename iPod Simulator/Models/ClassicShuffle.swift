import Foundation

enum ShuffleSetting: Int, CaseIterable {
	case off, songs, albums

	var title: String {
		switch self {
		case .off:
			"关闭"
		case .songs:
			"歌曲"
		case .albums:
			"专辑"
		}
	}

	func moving(_ steps: Int) -> Self
	{
		let offset = rawValue + steps.clamped(to: -2 ... 2)
		return Self(rawValue: offset.clamped(to: 0 ... 2)) ?? self
	}
}

extension PlaybackQueue {
	/// An album plan is a permutation of positions, not of library IDs.
	/// This also preserves repeated songs and playlist membership.
	mutating func arrangeAlbums(_ albums: [AlbumGroup])
	{
		guard let index else {
			return
		}
		var positions = [Int: [Int]]()
		for (position, song) in group.indices.enumerated() {
			positions[song, default: []].append(position)
		}
		var first = [Int]()
		var blocks = [[Int]]()
		for album in albums {
			let block = album.song_indices.flatMap {
				positions[$0] ?? []
			}
			guard !block.isEmpty else {
				continue
			}
			if album.song_indices.contains(index) {
				first = block
			} else {
				blocks.append(block)
			}
		}
		let plan = first + blocks.shuffled().flatMap { $0 }
		albumOrder = plan.count == group.indices.count ? plan : nil
	}

	mutating func moveInAlbums(
		_ order: [Int], forward: Bool, repeating: RepeatMode
	) -> Bool
	{
		guard let position = order.firstIndex(of: cursor) else {
			return false
		}
		let next = position + (forward ? 1 : -1)
		if repeating == .off && !order.indices.contains(next) {
			return false
		}
		cursor = order[(next + order.count) % order.count]
		return true
	}
}
