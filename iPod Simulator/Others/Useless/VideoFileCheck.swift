//
//  VideoFileCheck.swift
//  iPod Simulator
//
//  Created by 杨哲仁 on 2025/9/7.
//

/*
import AVFoundation
import UIKit

struct Video: Identifiable {
    let id = UUID()
    let fileName: String
    let duration: Double
    let artwork: UIImage?
}

class VideoViewModel: ObservableObject {
    @Published var videos: [Video] = []
    @Published var selectedIndex: Int = 0

    let supportedExtensions = ["mp4", "mov", "m4v", "avi", "mkv"]

    func loadVideos() async {
        var result: [Video] = []
        if let path = Bundle.main.resourcePath {
            let files = try? FileManager.default.contentsOfDirectory(atPath: path)
            let videoFiles = files?.filter {
                supportedExtensions.contains(URL(fileURLWithPath: $0).pathExtension.lowercased())
            } ?? []

            for file in videoFiles {
                let url = Bundle.main.url(forResource: file, withExtension: nil)!
                let asset = AVAsset(url: url)
                let duration = asset.duration.seconds
                var artwork: UIImage? = nil
                do {
                    let metadata = try await asset.load(.commonMetadata)
                    for item in metadata {
                        if item.commonKey?.rawValue == "artwork",
                           let data = item.dataValue,
                           let image = UIImage(data: data) {
                            artwork = image
                        }
                    }
                } catch {
                    print("Metadata loading failed: \(error)")
                }
                result.append(Video(fileName: file, duration: duration, artwork: artwork))
            }
        }
        DispatchQueue.main.async {
            self.videos = result
        }
    }
}
*/
