import CoreText
import SwiftUI
import UIKit

extension ReviewRegression {
  static func test_classic_artwork() {
    // The light stripe near the bottom must be mirrored directly beneath the cover.
    var song = songs()[0]
    song.artwork = UIGraphicsImageRenderer(size: CGSize(width: 90, height: 90)).image { context in
      UIColor.black.setFill()
      context.fill(CGRect(x: 0, y: 0, width: 90, height: 90))
      UIColor.white.setFill()
      context.fill(CGRect(x: 10, y: 83, width: 10, height: 4))
    }
    let view = ClassicArtwork(song: song, size: 90, presentation: .jacket)
      .frame(width: 100, height: 120, alignment: .top).background(.white)
    let image = ImageRenderer(content: view).cgImage!
    let context = CGContext(data: nil, width: 100, height: 120, bitsPerComponent: 8, bytesPerRow: 100,
                            space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue)!
    context.draw(image, in: CGRect(x: 0, y: 0, width: 100, height: 120))
    let pixels = context.data!.assumingMemoryBound(to: UInt8.self)
    func gray(_ x: Int, _ y: Int) -> UInt8 { pixels[y * context.bytesPerRow + x] }
    expect(gray(4, 50) == 255 && gray(5, 50) == 0 && gray(95, 50) == 255,
           "a square jacket has no outer stroke or shadow")
    expect(gray(20, 94) == 255 && gray(20, 91) < 240 && gray(20, 98) < 250,
           "the reflection is a vertically flipped copy of the same artwork")
    expect(gray(50, 90) < gray(50, 99) && gray(50, 99) < gray(50, 106)
           && gray(50, 106) < 255 && gray(50, 110) == 255 && gray(50, 115) == 255,
           "the reflection fades completely within the first two ninths of the jacket")
  }

  static func test_pod_fonts() {
    let url = Bundle.main.url(forResource: "MyriadPro-Regular", withExtension: "otf")!
    // Unlike the app, the command-line runner does not load UIAppFonts.
    CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
    for weight in [Font.Weight.regular, .semibold] {
      let face = PodFont.face(15, weight: weight)
      expect(face.fontName == "MyriadPro-Regular" && face.pointSize == 15,
             "the bundled face is used at the LCD's fixed point size")
      let chinese = CTFontCreateForString(face, "专辑" as CFString, CFRange(location: 0, length: 2))
      let expected = weight == .regular
        ? ["STHeitiSC-Light", "PingFangSC-Regular"] : ["STHeitiSC-Medium", "PingFangSC-Medium"]
      expect(expected.contains(CTFontCopyPostScriptName(chinese) as String),
             "Chinese uses a legible weight on both Heiti and PingFang systems")
    }
  }
}
