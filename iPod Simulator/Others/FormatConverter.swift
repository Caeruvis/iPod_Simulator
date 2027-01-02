//
//  FormatConverter.swift
//  iPod Simulator
//
//  Created by 杨哲仁 on 2025/7/9.
//

import SwiftUI
import AVFoundation

struct FormatConverter: View {
	@State private var conversion_logs: [String] = []
	@State private var is_converting = false

	var body: some View {
		VStack(spacing: 20) {
			Text("FLAC to Apple Lossless").iPodTextStyle(.title2)
				.bold()

			ScrollView {
				VStack(alignment: .leading, spacing: 6) {
					ForEach(conversion_logs, id: \.self) {
						log in
						Text(log).iPodTextStyle(
							.caption1
						)
						.foregroundColor(
							log.contains(
								"√")
								? .green
								: .red
						).frame(
							maxWidth:
								.infinity,
							alignment:
								.leading
						)
					}
				}
			}.frame(height: 300).padding().background(
				Color(.systemGray6)
			).cornerRadius(10)

			Button(action: start_batch_conversion) {
				Text(is_converting ? "正在转换..." : "开始批量转换")
					.padding().background(Color.blue)
					.foregroundColor(
						.white
					).clipShape(
						RoundedRectangle(
							cornerRadius: 10))
			}.disabled(is_converting)
		}.iPodTextStyle(.body).padding()
	}

	@MainActor
	func start_batch_conversion()
	{
		guard !is_converting else {
			return
		}
		guard let directory = Bundle.main.resourceURL else {
			conversion_logs.append("无法访问资源路径")
			return
		}
		do {
			let files = try AudioConversionFiles.flac_files(
				in: directory)
			guard !files.isEmpty else {
				conversion_logs.append("找不到任何 .flac 文件")
				return
			}
			is_converting = true
			conversion_logs = []
			Task { await run_batch(files) }
		} catch {
			conversion_logs.append(
				"遍历资源失败: \(error.localizedDescription)")
		}
	}

	@MainActor
	private func run_batch(_ files: [URL]) async
	{
		defer {
			is_converting = false
		}
		for file in files {
			let succeeded = await convert_file(file)
			let result = succeeded ? "转换成功" : "转换失败"
			conversion_logs.append(
				"\(file.lastPathComponent) \(result)")
		}
	}
}

#Preview { FormatConverter() }
