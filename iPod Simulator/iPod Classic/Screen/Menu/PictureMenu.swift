//
//  PictureMenu.swift
//  iPod Simulator
//
//  Created by 杨哲仁 on 2025/9/9.
//

import SwiftUI

struct PictureView: View {
    @EnvironmentObject var menuController: MenuController
    @State private var selectedImage: UIImage? = nil
    
    let columns = Array(repeating: GridItem(.flexible(), spacing: 4), count: 4)
    
    var body: some View {
        ZStack {
            // 缩略图界面
            if selectedImage == nil {
                ScrollView {
                    LazyVGrid(columns: columns, spacing: 4) {
                        ForEach(menuController.menuCase.pictureItems.indices, id: \.self) { index in
                            PictureThumbnailView(url: menuController.menuCase.pictureItems[index])
                                .aspectRatio(1, contentMode: .fill)
                                .clipped()
                                .overlay(
                                    RoundedRectangle(cornerRadius: 4)
                                        .stroke(menuController.serial.selectedIndex == index ? Color.blue : Color.clear, lineWidth: 3)
                                )
                                .onTapGesture {
                                    menuController.serial.selectedIndex = index
                                }
                        }
                    }
                    .padding(4)
                }
            }
            
            // 全屏显示大图
            if let image = selectedImage {
                ZStack {
                    Color.black.edgesIgnoringSafeArea(.all)
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFit()
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(Color.black)
                        .onTapGesture {
                            // 点击返回缩略图界面
                            selectedImage = nil
                        }
                }
            }
        }
        .onAppear {
            menuController.menuCase.pictureItems = loadPicturesFromBundle()
            menuController.menuCase.isPictureOpen = false
            
            // 绑定中间按钮回调
            menuController.onTapAction = { selectedIndex in
                if selectedImage == nil {
                    openPicture(at: selectedIndex)
                }
            }
        }
        .onChange(of: menuController.menuCase.isPictureOpen) { _, isOpen in
            if !isOpen {
                selectedImage = nil
            }
        }
        .onChange(of: menuController.serial.selectedIndex) { _, selectedIndex in
            if menuController.menuCase.isPictureOpen {
                openPicture(at: selectedIndex)
            }
        }
    }
    
    func loadPicturesFromBundle() -> [URL] {
        let imageExtensions = ["jpg", "jpeg", "png", "heic", "heif"]
        var urls: [URL] = []
        for ext in imageExtensions {
            if let files = Bundle.main.urls(forResourcesWithExtension: ext, subdirectory: nil) {
                urls.append(contentsOf: files)
            }
        }
        return urls
    }
    
    func openPicture(at index: Int) {
        guard menuController.menuCase.pictureItems.indices.contains(index) else { return }
        let url = menuController.menuCase.pictureItems[index]
        if let data = try? Data(contentsOf: url), let image = UIImage(data: data) {
            selectedImage = image
            menuController.menuCase.isPictureOpen = true
        }
    }
    
    /// Menu 按钮调用
    func handleMenuButton() {
        if selectedImage != nil {
            selectedImage = nil
            menuController.menuCase.isPictureOpen = false
        }
    }
}

struct PictureThumbnailView: View {
    let url: URL
    
    var body: some View {
        if let image = loadImage(url: url) {
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color.gray)
                .clipped()
        } else {
            Color.gray
        }
    }
    
    func loadImage(url: URL) -> UIImage? {
        guard let data = try? Data(contentsOf: url), let image = UIImage(data: data) else { return nil }
        return cropToSquare(image: image)
    }
    
    func cropToSquare(image: UIImage) -> UIImage {
        let size = min(image.size.width, image.size.height)
        let x = (image.size.width - size) / 2
        let y = (image.size.height - size) / 2
        let cropRect = CGRect(x: x, y: y, width: size, height: size)
        if let cgImage = image.cgImage?.cropping(to: cropRect) {
            return UIImage(cgImage: cgImage)
        }
        return image
    }
}
