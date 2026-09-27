//
//  Allsongs.swift
//  iPod Simulator
//
//  Created by 杨哲仁 on 2025/9/9.
//

import SwiftUI

struct Allsongs: View{
    @EnvironmentObject var vm: MusicPlayerViewModel
    @EnvironmentObject var serial: Index
    @EnvironmentObject var menuCase: MenuCase
    @EnvironmentObject var menuController: MenuController
    
    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(vm.songs.enumerated()), id: \.offset) { index, song in
                        SongRowView(
                            song: song,
                            isSelected: index == serial.selectedIndex
                        ) {
                            serial.selectedIndex = index
                        }
                        .id(index)
                    }
                }
            }
            .scrollIndicators(.hidden)
            .onChange(of: serial.selectedIndex) { _, selectedIndex in
                withAnimation(.linear(duration: 0.1)) {
                    proxy.scrollTo(selectedIndex, anchor: .center)
                }
            }
        }
        .onAppear {
            serial.selectedIndex = 0

            menuController.onTapAction = { selectedIndex in
                guard vm.songs.indices.contains(selectedIndex) else { return }
                vm.playSong(at: selectedIndex)
                menuCase.navigate(to: .nowPlaying)
            }
        }
        .frame(width: 288, height: 192)
    }
}

struct SongRowView: View {
    @EnvironmentObject var vm: MusicPlayerViewModel
    
    let song: Song
    let isSelected: Bool
    let onTap: () -> Void
    
    var body: some View {
        HStack(alignment: .top) {
            if let cover = song.artwork {
                Image(uiImage: cover)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 40, height: 40)
                    .clipped()
            } else {
                Rectangle()
                    .fill(Color.gray)
                    .frame(width: 40, height: 40)
            }
            
            VStack(alignment: .leading, spacing: 4) {
                Text(song.name)
                    .font(.body)
                    .foregroundColor(isSelected ? .white : .black)
                    .lineLimit(1)
                    .truncationMode(.tail)
                Text("\(song.artist) - \(song.album)")
                    .font(.caption)
                    .foregroundColor(isSelected ? .white : .black)
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
            
            Spacer()
            
            if isSelected {
                Image(systemName: "chevron.right")
                    .foregroundColor(.white)
            }
        }
        .padding(.horizontal)
        .frame(height: 48)
        .background(isSelected ? AnyView(LinearGradient(colors: [.skyblue, .blue], startPoint: .top, endPoint: .bottom)) : AnyView(Color.white))
    }
}
