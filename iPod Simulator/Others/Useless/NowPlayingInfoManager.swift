//
//  NowPlayingInfoManager.swift
//  iPod Simulator
//
//  Created by 杨哲仁 on 2025/9/9.
//

/*
import MediaPlayer

class NowPlayingInfoManager {
    static let shared = NowPlayingInfoManager()
    
    private init() {}
    
    func updateInfo(for song: Song) {
        var info: [String: Any] = [
            MPMediaItemPropertyTitle: song.title,
            MPMediaItemPropertyArtist: song.artist,
            MPMediaItemPropertyAlbumTitle: song.album,
            MPMediaItemPropertyPlaybackDuration: song.duration
        ]
        
        if let artwork = song.artwork {
            info[MPMediaItemPropertyArtwork] = MPMediaItemArtwork(boundsSize: artwork.size) { _ in artwork }
        }
        
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }
}
*/
