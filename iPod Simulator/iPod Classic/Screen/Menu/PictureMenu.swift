//
//  PictureMenu.swift
//  iPod Simulator
//
//  Created by 杨哲仁 on 2025/9/9.
//

import SwiftUI

struct PictureView: View {
	@EnvironmentObject var menu_controller: MenuController
	@State private var selected_image: UIImage? = nil

	let columns = Array(
		repeating: GridItem(.flexible(), spacing: 4), count: 4)

	var body: some View {
		ZStack {
			// 缩略图界面
			if selected_image == nil {
				ScrollView {
					LazyVGrid(columns: columns, spacing: 4)
					{
						ForEach(
							menu_controller
								.menu_case
								.picture_items
								.indices,
							id: \.self
						) { index in
							PictureThumbnailView(
								url:
									menu_controller
									.menu_case
									.picture_items[
										index
									]
							)
							.aspectRatio(
								1,
								contentMode:
									.fill
							)
							.clipped()
							.overlay(
								RoundedRectangle(
									cornerRadius:
										4
								)
								.stroke(
									menu_controller
										.serial
										.selected_index
										== index
										? Color
											.blue
										: Color
											.clear,
									lineWidth:
										3
								)
							)
							.onTapGesture {
								menu_controller
									.serial
									.selected_index =
									index
							}
						}
					}
					.padding(4)
				}
			}

			// 全屏显示大图
			if let image = selected_image {
				ZStack {
					Color.black.edgesIgnoringSafeArea(.all)
					Image(uiImage: image)
						.resizable()
						.scaledToFit()
						.frame(
							maxWidth: .infinity,
							maxHeight: .infinity
						)
						.background(Color.black)
						.onTapGesture {
							// 点击返回缩略图界面
							selected_image = nil
						}
				}
			}
		}
		.onAppear {
			menu_controller.menu_case.picture_items =
				load_pictures_from_bundle()
			menu_controller.menu_case.is_picture_open = false

			// 绑定中间按钮回调
			menu_controller.on_tap_action = { selected_index in
				if selected_image == nil {
					open_picture(at: selected_index)
				}
			}
		}
		.onChange(of: menu_controller.menu_case.is_picture_open) {
			_, is_open in
			if !is_open {
				selected_image = nil
			}
		}
		.onChange(of: menu_controller.serial.selected_index) {
			_, selected_index in
			if menu_controller.menu_case.is_picture_open {
				open_picture(at: selected_index)
			}
		}
	}

	func load_pictures_from_bundle() -> [URL]
	{
		let image_extensions = ["jpg", "jpeg", "png", "heic", "heif"]
		var urls: [URL] = []
		for ext in image_extensions {
			if let files = Bundle.main.urls(
				forResourcesWithExtension: ext,
				subdirectory: nil) {
				urls.append(contentsOf: files)
			}
		}
		return urls
	}

	func open_picture(at index: Int)
	{
		guard
			menu_controller.menu_case.picture_items.indices
				.contains(index)
		else {
			return
		}
		let url = menu_controller.menu_case.picture_items[index]
		if let data = try? Data(contentsOf: url),
			let image = UIImage(data: data) {
			selected_image = image
			menu_controller.menu_case.is_picture_open = true
		}
	}

	/// Menu 按钮调用
	func handle_menu_button()
	{
		if selected_image != nil {
			selected_image = nil
			menu_controller.menu_case.is_picture_open = false
		}
	}
}

struct PictureThumbnailView: View {
	let url: URL

	var body: some View {
		if let image = load_image(url: url) {
			Image(uiImage: image)
				.resizable()
				.scaledToFill()
				.frame(
					maxWidth: .infinity,
					maxHeight: .infinity
				)
				.background(Color.gray)
				.clipped()
		} else {
			Color.gray
		}
	}

	func load_image(url: URL) -> UIImage?
	{
		guard let data = try? Data(contentsOf: url),
			let image = UIImage(data: data)
		else {
			return nil
		}
		return crop_to_square(image: image)
	}

	func crop_to_square(image: UIImage) -> UIImage
	{
		let size = min(image.size.width, image.size.height)
		let x = (image.size.width - size) / 2
		let y = (image.size.height - size) / 2
		let crop_rect = CGRect(x: x, y: y, width: size, height: size)
		if let cg_image = image.cgImage?.cropping(to: crop_rect) {
			return UIImage(cgImage: cg_image)
		}
		return image
	}
}
