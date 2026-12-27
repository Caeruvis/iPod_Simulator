import MusicKit
import Foundation

/// A library song, its catalog counterpart and a temporary queue entry can
/// have different IDs. Never match repeated titles by title alone.
struct MusicQueueIndex {
	private var entry: [String: Int] = [:]
	private var song: [String: [Int]] = [:]
	private var title: [String: [Int]] = [:]
	private var artists: [String] = []
	private var playbackOrder: [Int] = []

	init()
	{}

	init(items: [MusicKit.Song], entries: [MusicPlayer.Queue.Entry])
	{
		for (position, item) in items.enumerated() {
			let id = item.id.rawValue
			song[id, default: []].append(position)
			title[item.title, default: []].append(position)
			artists.append(item.artistName)
			playbackOrder.append(position)
		}
		bind(entries, order: playbackOrder)
	}

	mutating func bind(_ entries: [MusicPlayer.Queue.Entry], order: [Int])
	{
		guard entries.count == order.count, order.count == artists.count
		else {
			return
		}
		playbackOrder = order
		for (item, position) in zip(entries, order) {
			entry[item.id] = position
		}
	}

	func resolve(
		entryID: String, songID: String?, name: String, artist: String?,
		liveIndex: @autoclosure () -> Int?
	) -> Int?
	{
		let direct = entry[entryID]
		let candidates = songID.flatMap { song[$0] }
		if let candidates {
			if let direct, candidates.contains(direct) {
				return direct
			}
			if candidates.count == 1 {
				return candidates[0]
			}
		}
		// Entry IDs can outlive a transient item. When a catalog ID replaces
		// a library ID, a different known title/artist wins over the old binding.
		let names = title[name] ?? []
		let matches =
			artist.map { a in names.filter { artists[$0] == a } }
			?? []
		let choices = candidates ?? (matches.isEmpty ? names : matches)
		if let direct,
			choices.contains(direct)
				|| (choices.isEmpty && name.isEmpty) {
			return direct
		}
		if choices.count == 1 {
			return choices[0]
		}

		// Use the live queue position for duplicates or redacted metadata only.
		if let index = liveIndex(),
			playbackOrder.indices.contains(index) {
			let position = playbackOrder[index]
			if choices.isEmpty || choices.contains(position) {
				return position
			}
		}
		return nil
	}
}
