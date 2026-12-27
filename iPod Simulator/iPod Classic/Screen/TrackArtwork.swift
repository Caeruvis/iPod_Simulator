import SwiftUI
import MusicKit

struct TrackArtwork: View {
	let song: Song?
	let size: CGFloat

	var body: some View {
		ZStack {
			LinearGradient(
				colors: [
					Color(white: 0.9), Color(white: 0.64)
				],
				startPoint: .topLeading,
				endPoint: .bottomTrailing)
			Image(systemName: "music.note").font(
				.system(size: size * 0.48)
			).foregroundStyle(Color(white: 0.38))
			if let image = song?.artwork {
				Image(uiImage: image).resizable().scaledToFill()
			} else if let artwork = song?.musicArtwork {
				ArtworkImage(artwork, width: size, height: size)
			}
		}
		.frame(width: size, height: size)
		.clipped()
		.accessibilityHidden(true)
	}
}

/// Resolve the image once so a cover and its reflection change together.
struct ClassicArtwork: View {
	enum Presentation {
		case tile, jacket, coverFlow
	}

	let song: Song?
	let size: CGFloat
	var presentation: Presentation = .tile
	@Environment(\.displayScale) private var scale

	var body: some View {
		Group {
			if let image = song?.artwork {
				cover(Image(uiImage: image))
			} else if let artwork = song?.musicArtwork,
				let url = artwork.url(
					width: pixels, height: pixels) {
				remote(artwork, url: url).id(url)
			} else {
				cover(nil)
			}
		}
		.accessibilityHidden(true)
	}

	private var pixels: Int { Int(ceil(size * scale)) }

	@ViewBuilder private func remote(_ artwork: Artwork, url: URL)
		-> some View
	{
		if url.scheme == "https" || url.scheme == "http" {
			AsyncImage(url: url, scale: scale) { phase in
				cover(phase.image)
			}
		} else {
			// Let MusicKit resolve device-managed library URLs.
			present(
				ArtworkImage(artwork, width: size, height: size)
			)
		}
	}

	// In the original ten-stop gradient only the first two stops have visible color.
	private var reflection: LinearGradient {
		LinearGradient(
			stops: [
				.init(color: .white.opacity(0.3), location: 0),
				.init(
					color: .white.opacity(0.1),
					location: 1.0 / 9),
				.init(color: .clear, location: 2.0 / 9)
			], startPoint: .top, endPoint: .bottom)
	}

	private func cover(_ image: Image?) -> some View
	{
		present(
			Group {
				if let image {
					if presentation == .jacket {
						image.resizable()
					} else {
						image.resizable().scaledToFill()
					}
				} else {
					ClassicMissingArtwork()
				}
			})
	}

	@ViewBuilder private func present<Content: View>(_ content: Content)
		-> some View
	{
		let artwork = content.frame(width: size, height: size).clipped()
		switch presentation {
		case .tile:
			artwork
		case .jacket:
			ZStack {
				artwork
				artwork.scaleEffect(y: -1)
					.mask(reflection)
					.offset(y: size)
			}
			.rotation3DEffect(
				.degrees(15), axis: (x: 0, y: 1, z: 0))
		case .coverFlow:
			VStack(spacing: 0) {
				artwork.overlay(
					Rectangle().stroke(
						.black.opacity(0.14),
						lineWidth: 0.6)
				)
				.shadow(
					color: .black.opacity(0.42), radius: 3,
					y: 2)
				artwork.scaleEffect(y: -1)
					.mask(
						LinearGradient(
							colors: [
								.white.opacity(
									0.3),
								.clear
							], startPoint: .top,
							endPoint: .bottom)
					)
					.frame(height: 22, alignment: .top)
					.clipped()
			}
		}
	}
}

/// The default tile's double note is drawn at the target resolution.
struct ClassicMissingArtwork: View {
	var body: some View {
		LinearGradient(
			colors: [
				Color(red: 0.68, green: 0.72, blue: 0.76),
				Color(red: 0.39, green: 0.44, blue: 0.50)
			], startPoint: .top, endPoint: .bottom
		)
		.overlay {
			BeamedNotes().fill(.white.opacity(0.87))
		}
		.accessibilityHidden(true)
	}

	private struct BeamedNotes: Shape {
		func path(in rect: CGRect) -> Path
		{
			var path = Path()
			path.move(to: CGPoint(x: 37, y: 25))
			path.addLine(to: CGPoint(x: 80, y: 17))
			path.addLine(to: CGPoint(x: 80, y: 62))
			path.addCurve(
				to: CGPoint(x: 59, y: 67),
				control1: CGPoint(x: 80, y: 72),
				control2: CGPoint(x: 59, y: 77))
			path.addCurve(
				to: CGPoint(x: 75, y: 57),
				control1: CGPoint(x: 59, y: 60),
				control2: CGPoint(x: 69, y: 56))
			path.addLine(to: CGPoint(x: 75, y: 30))
			path.addLine(to: CGPoint(x: 42, y: 36))
			path.addLine(to: CGPoint(x: 42, y: 70))
			path.addCurve(
				to: CGPoint(x: 21, y: 75),
				control1: CGPoint(x: 42, y: 80),
				control2: CGPoint(x: 21, y: 85))
			path.addCurve(
				to: CGPoint(x: 37, y: 65),
				control1: CGPoint(x: 21, y: 68),
				control2: CGPoint(x: 31, y: 64))
			path.closeSubpath()
			return path.applying(
				CGAffineTransform(
					translationX: rect.minX, y: rect.minY
				)
				.scaledBy(
					x: rect.width / 100,
					y: rect.height / 100))
		}
	}
}
