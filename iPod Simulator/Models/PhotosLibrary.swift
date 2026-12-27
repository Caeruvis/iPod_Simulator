import Foundation
import Photos
import UIKit
import AVFoundation

enum MediaResource: Hashable, Sendable {
	case file(URL)
	case asset(PHAsset, modified: Date?)

	var title: String {
		switch self {
		case .file(let url):
			url.deletingPathExtension().lastPathComponent
		case .asset(let asset, _):
			asset.creationDate?.formatted(
				date: .abbreviated, time: .shortened)
				?? (asset.mediaType == .video ? "视频" : "照片")
		}
	}

	var isSystemAsset: Bool {
		if case .asset = self {
			return true
		}
		return false
	}
}

extension Array where Element == MediaResource {
	/// Keep an open viewer on the same item when the shared library changes.
	func position(of index: Int, in previous: [MediaResource]) -> Int?
	{
		guard previous.indices.contains(index) else {
			return nil
		}
		let item = previous[index]
		if case .asset(let source, _) = item {
			return firstIndex {
				if case .asset(let candidate, _) = $0 {
					return source.localIdentifier
						== candidate.localIdentifier
				}
				return false
			}
		}
		return firstIndex(of: item)
	}
}

struct PhotoIndex: Sendable {
	var images: [MediaResource] = []
	var videos: [MediaResource] = []

	mutating func append(_ resource: MediaResource, type: PHAssetMediaType)
	{
		switch type {
		case .image:
			images.append(resource)
		case .video:
			videos.append(resource)
		default:
			break
		}
	}
}

extension PHAuthorizationStatus {
	var permitsReading: Bool { self == .authorized || self == .limited }

	var photoTitle: String {
		switch self {
		case .authorized:
			"全部照片"
		case .limited:
			"部分照片"
		case .denied:
			"已拒绝"
		case .restricted:
			"访问受限"
		default:
			"尚未授权"
		}
	}
}

@MainActor
protocol PhotoSource: AnyObject {
	var status: PHAuthorizationStatus { get }
	func request() async -> PHAuthorizationStatus
	func assets() async -> PhotoIndex
	func observe(_ changed: (@MainActor () -> Void)?)
}

@MainActor
final class PhotosLibrary: NSObject, PhotoSource, PHPhotoLibraryChangeObserver {
	private var changed: (@MainActor () -> Void)?

	var status: PHAuthorizationStatus {
		PHPhotoLibrary.authorizationStatus(for: .readWrite)
	}

	func request() async -> PHAuthorizationStatus
	{
		await PHPhotoLibrary.requestAuthorization(for: .readWrite)
	}

	func assets() async -> PhotoIndex
	{
		guard status.permitsReading else {
			return PhotoIndex()
		}
		return await Self.fetch()
	}

	/// Fetch metadata only. Do not duplicate the library or render every image.
	private nonisolated static func fetch() async -> PhotoIndex
	{
		let options = PHFetchOptions()
		options.includeHiddenAssets = false
		options.sortDescriptors = [
			NSSortDescriptor(key: "creationDate", ascending: false)
		]
		options.predicate = NSPredicate(
			format: "mediaType == %d OR mediaType == %d",
			PHAssetMediaType.image.rawValue,
			PHAssetMediaType.video.rawValue)
		let result = PHAsset.fetchAssets(with: options)
		var index = PhotoIndex()
		for n in 0 ..< result.count {
			guard !Task.isCancelled else {
				return PhotoIndex()
			}
			let item = result.object(at: n)
			index.append(
				.asset(item, modified: item.modificationDate),
				type: item.mediaType)
		}
		return index
	}

	func observe(_ changed: (@MainActor () -> Void)?)
	{
		if changed != nil && self.changed == nil {
			PHPhotoLibrary.shared().register(self)
		} else if changed == nil && self.changed != nil {
			PHPhotoLibrary.shared().unregisterChangeObserver(self)
		}
		self.changed = changed
	}

	nonisolated func photoLibraryDidChange(_ change: PHChange)
	{
		Task { @MainActor [weak self] in self?.changed?() }
	}

	isolated deinit
	{
		if changed != nil {
			PHPhotoLibrary.shared().unregisterChangeObserver(self)
		}
	}
}

/// Requests are scoped to a visible thumbnail, viewer or video session.
/// Cancelling the consumer also cancels a pending iCloud transfer.
enum PhotoContent {
	static func thumbnail(_ asset: PHAsset, pixels: Int, fit: Bool) async
		-> UIImage?
	{
		let options = PHImageRequestOptions()
		options.deliveryMode = .highQualityFormat
		options.resizeMode = .fast
		options.isNetworkAccessAllowed = true
		let images = AsyncStream<UIImage> { continuation in
			let manager = PHImageManager.default()
			let id = manager.requestImage(
				for: asset,
				targetSize: CGSize(
					width: pixels, height: pixels),
				contentMode: fit ? .aspectFit : .aspectFill,
				options: options
			) { @Sendable image, info in
				if let image {
					continuation.yield(image)
				}
				continuation.finish()
			}
			continuation.onTermination = { reason in
				if case .cancelled = reason {
					manager.cancelImageRequest(id)
				}
			}
		}
		for await image in images {
			return image
		}
		return nil
	}

	@MainActor
	static func video(_ asset: PHAsset) async -> AVPlayerItem?
	{
		let options = PHVideoRequestOptions()
		options.isNetworkAccessAllowed = true
		options.deliveryMode = .automatic
		let items = AsyncStream<AVPlayerItem> { continuation in
			let manager = PHImageManager.default()
			let id = manager.requestPlayerItem(
				forVideo: asset, options: options
			) { @Sendable item, _ in
				if let item {
					continuation.yield(item)
				}
				continuation.finish()
			}
			continuation.onTermination = { reason in
				if case .cancelled = reason {
					manager.cancelImageRequest(id)
				}
			}
		}
		for await item in items {
			return item
		}
		return nil
	}
}
