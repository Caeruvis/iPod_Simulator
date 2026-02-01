//
//  FormatConverter.swift
//  iPod Simulator
//
//  Created by 杨哲仁 on 2025/7/9.
//

import SwiftUI
import AVFoundation

struct FormatConverter: View {
    @State private var conversionLogs: [String] = []
    @State private var isConverting = false

    var body: some View {
        VStack(spacing: 20) {
            Text("批量 FLAC → Apple Lossless 转换")
                .font(.title2)
                .bold()

            ScrollView {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(conversionLogs, id: \.self) { log in
                        Text(log)
                            .font(.caption)
                            .foregroundColor(log.contains("√") ? .green : .red)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }
            .frame(height: 300)
            .padding()
            .background(Color(.systemGray6))
            .cornerRadius(10)

            Button(action: startBatchConversion) {
                Text(isConverting ? "正在转换..." : "开始批量转换")
                    .padding()
                    .background(Color.blue)
                    .foregroundColor(.white)
                    .clipShape(RoundedRectangle(cornerRadius: 10))
            }
            .disabled(isConverting)
        }
        .padding()
    }

    func startBatchConversion() {
        guard let bundlePath = Bundle.main.resourcePath else {
            conversionLogs.append("无法访问资源路径")
            return
        }

        do {
            let files = try FileManager.default.contentsOfDirectory(atPath: bundlePath)
            let flacFiles = files.filter { $0.lowercased().hasSuffix(".flac") }

            if flacFiles.isEmpty {
                conversionLogs.append("找不到任何 .flac 文件")
                return
            }

            isConverting = true
            conversionLogs = []
            Task {
                for file in flacFiles {
                    let inputURL = URL(fileURLWithPath: bundlePath).appendingPathComponent(file)
                    let outputURL = FileManager.default.temporaryDirectory.appendingPathComponent(file).deletingPathExtension().appendingPathExtension("m4a")

                    await withCheckedContinuation { continuation in
                        convertFLACtoAppleLossless(inputURL: inputURL, outputURL: outputURL) { success in
                            DispatchQueue.main.async {
                                if success {
                                    conversionLogs.append("\(file) 转换成功")
                                } else {
                                    conversionLogs.append("\(file) 转换失败")
                                }
                                continuation.resume()
                            }
                        }
                    }
                }
                isConverting = false
            }

        } catch {
            conversionLogs.append("遍历资源失败: \(error.localizedDescription)")
        }
    }
}

/// FLAC → Apple Lossless (ALAC) 转换函数
func convertFLACtoAppleLossless(inputURL: URL, outputURL: URL, completion: @escaping (Bool) -> Void) {
    let asset = AVAsset(url: inputURL)

    guard let audioTrack = asset.tracks(withMediaType: .audio).first else {
        print("找不到音频轨道")
        completion(false)
        return
    }

    do {
        let reader = try AVAssetReader(asset: asset)
        let writer = try AVAssetWriter(outputURL: outputURL, fileType: .m4a)

        let outputSettings: [String: Any] = [
            AVFormatIDKey: kAudioFormatAppleLossless,
            AVSampleRateKey: 44100,
            AVNumberOfChannelsKey: 2
        ]

        let readerOutput = AVAssetReaderTrackOutput(track: audioTrack, outputSettings: nil)
        reader.add(readerOutput)

        let writerInput = AVAssetWriterInput(mediaType: .audio, outputSettings: outputSettings)
        writer.add(writerInput)

        writerInput.expectsMediaDataInRealTime = false

        reader.startReading()
        writer.startWriting()
        writer.startSession(atSourceTime: .zero)

        let queue = DispatchQueue(label: "audioConversionQueue")
        writerInput.requestMediaDataWhenReady(on: queue) {
            while writerInput.isReadyForMoreMediaData {
                if let buffer = readerOutput.copyNextSampleBuffer() {
                    writerInput.append(buffer)
                } else {
                    writerInput.markAsFinished()
                    writer.finishWriting {
                        if writer.status == .completed {
                            completion(true)
                        } else {
                            print("写入失败: \(writer.error?.localizedDescription ?? "未知错误")")
                            completion(false)
                        }
                    }
                    break
                }
            }
        }
    } catch {
        print("转换失败: \(error.localizedDescription)")
        completion(false)
    }
}

#Preview {
    FormatConverter()
}
