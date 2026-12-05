import Foundation
import AVFoundation
import Vision
import CoreImage
import SwiftUI
import Combine

final class CameraTracker: ObservableObject {
    @Published var isRunning = false
    @Published var progress: Double = 0
    @Published var status = ""
    @Published var path: [CGPoint] = []
    @Published var stabilizedURL: URL?

    private let ciContext = CIContext(options: [.cacheIntermediates: false])

    func track(url: URL, start: Double, point: CGPoint, roiSize: CGFloat = 0.14) {
        guard !isRunning else { return }
        isRunning = true
        path = []
        progress = 0
        status = "跟踪中"
        stabilizedURL = nil

        Task.detached(priority: .userInitiated) { [weak self] in
            guard let self else { return }
            do {
                let points = try await self.runTrack(url: url, start: start, point: point, roiSize: roiSize)
                await MainActor.run {
                    self.path = points
                    self.isRunning = false
                    self.progress = 1
                    self.status = "跟踪完成，共 \(points.count) 帧"
                }
            } catch {
                await MainActor.run {
                    self.isRunning = false
                    self.status = "失败：\(error.localizedDescription)"
                }
            }
        }
    }

    func stabilize(url: URL) {
        guard !isRunning, path.count > 1 else { return }
        isRunning = true
        progress = 0
        status = "稳定导出中"
        let points = path

        Task.detached(priority: .userInitiated) { [weak self] in
            guard let self else { return }
            do {
                let out = try await self.runStabilize(url: url, points: points)
                await MainActor.run {
                    self.isRunning = false
                    self.progress = 1
                    self.status = "稳定版已生成"
                    self.stabilizedURL = out
                }
            } catch {
                await MainActor.run {
                    self.isRunning = false
                    self.status = "失败：\(error.localizedDescription)"
                }
            }
        }
    }

    private func report(_ value: Double, _ text: String) async {
        await MainActor.run {
            self.progress = value
            self.status = text
        }
    }

    private func runTrack(url: URL, start: Double, point: CGPoint, roiSize: CGFloat) async throws -> [CGPoint] {
        let asset = AVURLAsset(url: url)
        let tracks = try await asset.loadTracks(withMediaType: .video)
        guard let track = tracks.first else {
            throw NSError(domain: "CameraTracker", code: 1, userInfo: [NSLocalizedDescriptionKey: "没有视频轨"])
        }
        let duration = try await asset.load(.duration)
        let total = max(CMTimeGetSeconds(duration) - start, 0.1)

        let reader = try AVAssetReader(asset: asset)
        let output = AVAssetReaderTrackOutput(track: track, outputSettings: [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA
        ])
        output.alwaysCopiesSampleData = false
        reader.add(output)

        let sequence = VNSequenceRequestHandler()
        var request: VNTrackObjectRequest?
        var points: [CGPoint] = []

        while let sample = output.copyNextSampleBuffer() {
            let seconds = CMTimeGetSeconds(CMSampleBufferGetPresentationTimeStamp(sample))
            guard seconds >= start - 0.001,
                  let buffer = CMSampleBufferGetImageBuffer(sample) else { continue }

            if request == nil {
                let rect = CGRect(x: point.x - roiSize / 2,
                                  y: point.y - roiSize / 2,
                                  width: roiSize,
                                  height: roiSize)
                let flipped = CGRect(x: rect.minX, y: 1 - rect.maxY, width: rect.width, height: rect.height)
                let observation = VNDetectedObjectObservation(boundingBox: flipped)
                let req = VNTrackObjectRequest(detectedObjectObservation: observation)
                req.trackingLevel = .fast
                request = req
            }

            guard let req = request else { break }
            do {
                try sequence.perform([req], on: buffer)
            } catch {
                break
            }
            guard let observation = req.results?.first as? VNDetectedObjectObservation else { break }
            if observation.confidence < 0.25 && points.count > 2 { break }

            req.inputObservation = observation
            let box = observation.boundingBox
            let center = CGPoint(x: box.midX, y: 1 - box.midY)
            points.append(center)

            if points.count % 5 == 0 {
                await report(min((seconds - start) / total, 0.98), "跟踪中 \(points.count) 帧")
            }
        }
        return points
    }

    private func runStabilize(url: URL, points: [CGPoint]) async throws -> URL {
        let asset = AVURLAsset(url: url)
        let tracks = try await asset.loadTracks(withMediaType: .video)
        guard let track = tracks.first else {
            throw NSError(domain: "CameraTracker", code: 2, userInfo: [NSLocalizedDescriptionKey: "没有视频轨"])
        }
        let natural = try await track.load(.naturalSize)
        let transform = try await track.load(.preferredTransform)
        var width = Int(abs(natural.width))
        var height = Int(abs(natural.height))
        width = max(width - width % 2, 2)
        height = max(height - height % 2, 2)

        let reader = try AVAssetReader(asset: asset)
        let output = AVAssetReaderTrackOutput(track: track, outputSettings: [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA
        ])
        output.alwaysCopiesSampleData = false
        reader.add(output)

        let outURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("stable-\(UUID().uuidString).mov")
        let writer = try AVAssetWriter(outputURL: outURL, fileType: .mov)
        let input = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.h264,
            AVVideoWidthKey: width,
            AVVideoHeightKey: height,
            AVVideoCompressionPropertiesKey: [
                AVVideoAverageBitRateKey: 8_000_000
            ]
        ])
        input.transform = transform
        input.expectsMediaDataInRealTime = false
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
            kCVPixelBufferIOSurfacePropertiesKey as String: [:],
            kCVPixelBufferMetalCompatibilityKey as String: true
        ])
        writer.add(input)
        writer.startWriting()
        writer.startSession(atSourceTime: .zero)

        let origin = points.first ?? .zero
        var index = 0

        while let sample = output.copyNextSampleBuffer() {
            guard let buffer = CMSampleBufferGetImageBuffer(sample) else { continue }
            let pts = CMSampleBufferGetPresentationTimeStamp(sample)
            let p = points[min(index, points.count - 1)]
            let dx = (p.x - origin.x) * CGFloat(width)
            let dy = (p.y - origin.y) * CGFloat(height)
            index += 1

            guard let pool = adaptor.pixelBufferPool else { continue }
            var outBuf: CVPixelBuffer?
            CVPixelBufferPoolCreatePixelBuffer(kCFAllocatorDefault, pool, &outBuf)
            guard let frame = outBuf else { continue }

            let image = CIImage(cvPixelBuffer: buffer)
                .transformed(by: CGAffineTransform(translationX: -dx, y: dy))
            ciContext.render(image, to: frame)

            while !input.isReadyForMoreMediaData {
                usleep(2000)
            }
            adaptor.append(frame, withPresentationTime: pts)
        }

        input.markAsFinished()
        await writer.finishWriting()
        guard writer.status == .completed else {
            throw writer.error ?? NSError(domain: "CameraTracker", code: 3, userInfo: [NSLocalizedDescriptionKey: "写入失败"])
        }
        return outURL
    }
}
