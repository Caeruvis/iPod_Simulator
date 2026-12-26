import SwiftUI
import AVFoundation
import ImageIO

struct PictureView: View {
	@EnvironmentObject private var menu: MenuCase
	@EnvironmentObject private var vm: MusicPlayerViewModel
	var body: some View {
		if vm.pictures.isEmpty {
			ClassicEmpty(media: .photo)
		} else if menu.page.photoOpen
			&& vm.pictures.indices.contains(menu.selected_index) {
			MediaThumbnail(
				url: vm.pictures[menu.selected_index],
				fullSize: true
			)
			.frame(width: 288, height: 216)
			.background(.black)
			.onTapGesture { menu.back() }
		} else {
			ClassicMediaGrid(files: vm.pictures, video: false)
		}
	}
}

struct ClassicMediaGrid: View {
	@EnvironmentObject private var menu: MenuCase
	let files: [URL]
	let video: Bool

	var body: some View {
		let start = max(0, menu.selected_index / 4 - 1) * 4
		let indices = files.indices.dropFirst(start).prefix(12)
		LazyVGrid(
			columns: Array(
				repeating: GridItem(.fixed(66), spacing: 4),
				count: 4), spacing: 4
		) {
			ForEach(indices, id: \.self) { index in
				MediaThumbnail(url: files[index], video: video)
					.frame(width: 66, height: 58)
					.clipped()
					.overlay(
						Rectangle().strokeBorder(
							index
								== menu
								.selected_index
								? Color.blue
								: .clear,
							lineWidth: 3))
			}
		}
		.padding(.top, 4)
	}
}

struct MediaThumbnail: View {
	let url: URL
	var video = false
	var fullSize = false
	@State private var image: UIImage?
	@State private var failed = false

	var body: some View {
		GeometryReader { proxy in
		  ZStack {
		    if let image {
		      Image(uiImage: image).resizable().aspectRatio(contentMode: fullSize ? .fit : .fill)
		    } else if failed {
		      Image(systemName: "exclamationmark.triangle").foregroundStyle(.gray)
		    } else {
		      ProgressView()
		    }
		  }
		  .frame(width: proxy.size.width, height: proxy.size.height)
		  .clipped()
		}
		.task(id: url) {
			image = nil
			failed = false
			let size = fullSize ? 1_200 : 240
			let result = await Self.load(
				url: url, video: video, pixels: size)
			guard !Task.isCancelled else {
				return
			}
			image = result
			failed = result == nil
		}
		.accessibilityLabel(
			url.deletingPathExtension().lastPathComponent)
	}

	nonisolated static func load(url: URL, video: Bool, pixels: Int) async
		-> UIImage?
	{
		if video {
			let generator = AVAssetImageGenerator(
				asset: AVURLAsset(url: url))
			generator.appliesPreferredTrackTransform = true
			generator.maximumSize = CGSize(
				width: pixels, height: pixels)
			guard let result = try? await generator.image(at: .zero)
			else {
				return nil
			}
			return UIImage(cgImage: result.image)
		}
		guard let source = CGImageSourceCreateWithURL(url as CFURL, nil)
		else {
			return nil
		}
		let options: [CFString: Any] = [
			kCGImageSourceCreateThumbnailFromImageAlways: true,
			kCGImageSourceCreateThumbnailWithTransform: true,
			kCGImageSourceThumbnailMaxPixelSize: pixels
		]
		guard
			let image = CGImageSourceCreateThumbnailAtIndex(
				source, 0, options as CFDictionary)
		else {
			return nil
		}
		return UIImage(cgImage: image)
	}
}
