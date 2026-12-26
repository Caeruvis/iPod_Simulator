import SwiftUI
import AVFoundation
import ImageIO

struct PictureView: View {
	@EnvironmentObject private var menu: MenuCase
	@EnvironmentObject private var vm: MusicPlayerViewModel
	let page: ClassicPage

	var body: some View {
		if vm.pictures.isEmpty {
			ClassicEmpty(media: .photo)
		} else if page.photoOpen
			&& vm.pictures.indices.contains(page.cursor) {
			MediaThumbnail(
				url: vm.pictures[page.cursor], fullSize: true,
				keepPrevious: true
			)
			.frame(width: 288, height: 192)
			.background(.black)
			.onTapGesture { menu.back() }
		} else {
			ClassicMediaGrid(
				files: vm.pictures, video: false,
				selection: page.cursor)
		}
	}
}

struct ClassicMediaGrid: View {
	let files: [URL]
	let video: Bool
	let selection: Int

	var body: some View {
		ScrollViewReader { proxy in
			ScrollView {
				LazyVGrid(
					columns: Array(
						repeating: GridItem(
							.fixed(67), spacing: 4),
						count: 4),
					spacing: 4
				) {
					ForEach(files.indices, id: \.self) {
						index in
						MediaThumbnail(
							url: files[index],
							video: video
						)
						.frame(width: 67, height: 67)
						.clipped()
						.overlay {
							RoundedRectangle(
								cornerRadius: 4
							)
							.strokeBorder(
								index
									== selection
									? Color
										.blue
									: .clear,
								lineWidth: 3)
						}
						.id(index)
						.accessibilityIdentifier(
							"classic.media.\(index)"
						)
						.accessibilityAddTraits(
							index == selection
								? .isSelected
								: [])
					}
				}
				.padding(4)
			}
			.scrollIndicators(.hidden)
			.onAppear { proxy.scrollTo(selection) }
			.onChange(of: selection) { _, index in
				proxy.scrollTo(index)
			}
		}
		.frame(width: 288, height: 192)
	}
}

struct MediaThumbnail: View {
	let url: URL
	var video = false
	var fullSize = false
	var keepPrevious = false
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
			if !keepPrevious {
				image = nil
			}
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
