//
//  DataLoader.swift
//  iPod Simulator
//
//  Created by 杨哲仁 on 2025/9/9.
//

/*
import AVFoundation
import UIKit

struct MetadataLoader {
    static func loadSongs(from urls: [URL], completion: @escaping ([Song]) -> Void) {
        var songs: [Song] = []
        let group = DispatchGroup()
        
        for url in urls {
            group.enter()
            let asset = AVAsset(url: url)
            asset.loadValuesAsynchronously(forKeys: ["commonMetadata"]) {
                let title = asset.commonMetadata
                    .first(where: { $0.commonKey?.rawValue == "title" })?.stringValue ?? url.lastPathComponent
                let artist = asset.commonMetadata
                    .first(where: { $0.commonKey?.rawValue == "artist" })?.stringValue ?? "Unknown"
                let album = asset.commonMetadata
                    .first(where: { $0.commonKey?.rawValue == "albumName" })?.stringValue ?? "Unknown"
                let duration = CMTimeGetSeconds(asset.duration)
                var artwork: UIImage? = nil
                
                if let data = asset.commonMetadata
                    .first(where: { $0.commonKey?.rawValue == "artwork" })?.dataValue {
                    artwork = UIImage(data: data)
                }
                
                let song = Song(url: url, title: title, artist: artist, album: album, duration: duration, artwork: artwork)
                songs.append(song)
                group.leave()
            }
        }
        
        group.notify(queue: .main) {
            completion(songs)
        }
    }
}
*/
