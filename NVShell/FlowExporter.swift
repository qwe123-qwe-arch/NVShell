import Foundation
import AVFoundation
import Vision
import Metal
import CoreImage
import CoreVideo
import Combine

final class MetalWarp {
    static let shared = MetalWarp()

    private let device: MTLDevice
    private let queue: MTLCommandQueue
    private let pipeline: MTLComputePipelineState
    private let cache: CVMetalTextureCache

    private init?() {
        guard let dev = MTLCreateSystemDefaultDevice(),
              let cmd = dev.makeCommandQueue() else { return nil }

        let source = """
        #include <metal_stdlib>
        using namespace metal;

        kernel void warp_blend(texture2d<float, access::sample> srcA [[texture(0)]],
                               texture2d<float, access::sample> srcB [[texture(1)]],
                               texture2d<float, access::sample> flow [[texture(2)]],
                               texture2d<float, access::write> dst [[texture(3)]],
                               constant float &t [[buffer(0)]],
                               constant float &flip [[buffer(1)]],
                               uint2 gid [[thread_position_in_grid]]) {
            constexpr sampler s(coord::normalized, filter::linear, address::clamp_to_edge);
            float W = float(dst.get_width());
            float H = float(dst.get_height());
            float2 uv = (float2(gid) + 0.5) / float2(W, H);
            float2 d = flow.sample(s, uv).rg * flip;
            float2 off = float2(d.x / W, d.y / H);
            float4 a = srcA.sample(s, uv + off * t);
            float4 b = srcB.sample(s, uv - off * (1.0 - t));
            float4 c = mix(a, b, t);
            dst.write(float4(c.rgb, 1.0), gid);
        }
        """

        guard let lib = try? dev.makeLibrary(source: source, options: nil),
              let fn = lib.makeFunction(name: "warp_blend"),
              let ps = try? dev.makeComputePipelineState(function: fn) else { return nil }

        var metalCache: CVMetalTextureCache?
        let status = CVMetalTextureCacheCreate(kCFAllocatorDefault, nil, dev, nil, &metalCache)
        guard status == kCVReturnSuccess, let mc = metalCache else { return nil }

        device = dev
        queue = cmd
        pipeline = ps
        cache = mc
    }

    private func texture(_ buffer: CVPixelBuffer, format: MTLPixelFormat) -> MTLTexture? {
        let w = CVPixelBufferGetWidth(buffer)
        let h = CVPixelBufferGetHeight(buffer)
        var cvTexture: CVMetalTexture?
        let status = CVMetalTextureCacheCreateTextureFromImage(
            kCFAllocatorDefault, cache, buffer, nil, format, w, h, 0, &cvTexture
        )
        guard status == kCVReturnSuccess, let ct = cvTexture else { return nil }
        return CVMetalTextureGetTexture(ct)
    }

    func render(a: CVPixelBuffer, b: CVPixelBuffer, flow: CVPixelBuffer, t: Float, flip: Bool, into out: CVPixelBuffer) -> Bool {
        guard let ta = texture(a, format: .bgra8Unorm),
              let tb = texture(b, format: .bgra8Unorm),
              let tf = texture(flow, format: .rg32Float),
              let to = texture(out, format: .bgra8Unorm),
              let cmd = queue.makeCommandBuffer(),
              let enc = cmd.makeComputeCommandEncoder() else { return false }

        enc.setComputePipelineState(pipeline)
        enc.setTexture(ta, index: 0)
        enc.setTexture(tb, index: 1)
        enc.setTexture(tf, index: 2)
        enc.setTexture(to, index: 3)
        var tt = t
        var f: Float = flip ? -1 : 1
        enc.setBytes(&tt, length: MemoryLayout<Float>.size, index: 0)
        enc.setBytes(&f, length: MemoryLayout<Float>.size, index: 1)

        let tw = pipeline.threadExecutionWidth
        let th = max(pipeline.maxTotalThreadsPerThreadgroup / tw, 1)
        let group = MTLSize(width: tw, height: th, depth: 1)
        let grid = MTLSize(width: CVPixelBufferGetWidth(out), height: CVPixelBufferGetHeight(out), depth: 1)
        enc.dispatchThreads(grid, threadsPerThreadgroup: group)
        enc.endEncoding()
        cmd.commit()
        cmd.waitUntilCompleted()
        return true
    }
}

final class FlowExporter: ObservableObject {
    @Published var isRunning = false
    @Published var progress: Double = 0
    @Published var status = ""
    @Published var outputURL: URL?
    @Published var lastSeconds: Double = 0

    private let ciContext = CIContext(options: [.cacheIntermediates: false])

    func export(source: URL, flowWidth: Int = 640, scale: Double = 2.0) {
        guard !isRunning else { return }
        isRunning = true
        progress = 0
        status = "准备中"
        outputURL = nil

        Task.detached(priority: .userInitiated) { [weak self] in
            guard let self else { return }
            let started = Date()
            do {
                let url = try await self.run(source: source, flowWidth: flowWidth, scale: scale)
                let cost = Date().timeIntervalSince(started)
                await MainActor.run {
                    self.outputURL = url
                    self.isRunning = false
                    self.progress = 1
                    self.status = "完成，耗时 \(String(format: "%.1f", cost))s"
                    self.lastSeconds = cost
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

    private func run(source: URL, flowWidth: Int, scale: Double) async throws -> URL {
        let asset = AVURLAsset(url: source)
        let tracks = try await asset.loadTracks(withMediaType: .video)
        guard let track = tracks.first else {
            throw NSError(domain: "FlowExporter", code: 1, userInfo: [NSLocalizedDescriptionKey: "没有视频轨"])
        }
        let duration = try await asset.load(.duration)
        let nominal = try await track.load(.nominalFrameRate)
        let transform = try await track.load(.preferredTransform)
        let totalSeconds = CMTimeGetSeconds(duration)

        let reader = try AVAssetReader(asset: asset)
        let output = AVAssetReaderTrackOutput(track: track, outputSettings: [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA
        ])
        output.alwaysCopiesSampleData = true
        reader.add(output)

        let outURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("interp-\(UUID().uuidString).mov")

        let natural = try await track.load(.naturalSize)
        var width = Int(abs(natural.width))
        var height = Int(abs(natural.height))
        if width < 2 || height < 2 {
            width = 1080
            height = 1920
        }
        width = width - width % 2
        height = height - height % 2

        let writer = try AVAssetWriter(outputURL: outURL, fileType: .mov)
        let input = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.h264,
            AVVideoWidthKey: width,
            AVVideoHeightKey: height,
            AVVideoCompressionPropertiesKey: [
                AVVideoAverageBitRateKey: 8_000_000,
                AVVideoMaxKeyFrameIntervalKey: 60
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

        let fps = nominal > 0 ? Double(nominal) : 30
        let timescale: CMTimeScale = 600
        var previous: CVPixelBuffer?
        var previousTime: CMTime?
        let totalFrames = max(totalSeconds * fps, 1)
        var processed = 0.0

        while let sample = output.copyNextSampleBuffer() {
            guard let imageBuffer = CMSampleBufferGetImageBuffer(sample) else { continue }
            let pts = CMSampleBufferGetPresentationTimeStamp(sample)

            if let prev = previous, let prevTime = previousTime {
                let mid = CMTimeAdd(prevTime, CMTimeMultiplyByFloat64(CMTimeSubtract(pts, prevTime), multiplier: 0.5))
                if let flow = flowBuffer(from: prev, to: imageBuffer, width: flowWidth),
                   let pool = adaptor.pixelBufferPool {
                    var outBuf: CVPixelBuffer?
                    CVPixelBufferPoolCreatePixelBuffer(kCFAllocatorDefault, pool, &outBuf)
                    if let interp = outBuf,
                       MetalWarp.shared?.render(a: prev, b: imageBuffer, flow: flow, t: 0.5, flip: false, into: interp) == true {
                        let time = CMTime(seconds: CMTimeGetSeconds(mid), preferredTimescale: timescale)
                        adaptor.append(interp, withPresentationTime: time)
                    }
                }
            }

            if let pool = adaptor.pixelBufferPool {
                var outBuf: CVPixelBuffer?
                CVPixelBufferPoolCreatePixelBuffer(kCFAllocatorDefault, pool, &outBuf)
                if let frame = outBuf {
                    ciContext.render(CIImage(cvPixelBuffer: imageBuffer), to: frame)
                    adaptor.append(frame, withPresentationTime: CMTime(seconds: CMTimeGetSeconds(pts), preferredTimescale: timescale))
                }
            }

            previous = imageBuffer
            previousTime = pts
            processed += 1
            if Int(processed) % 3 == 0 {
                await report(min(processed / totalFrames, 0.98), "补帧中 \(Int(processed))/\(Int(totalFrames))")
            }
            while !input.isReadyForMoreMediaData {
                usleep(2000)
            }
        }

        if reader.status == .failed {
            throw reader.error ?? NSError(domain: "FlowExporter", code: 2, userInfo: [NSLocalizedDescriptionKey: "读取失败"])
        }
        input.markAsFinished()
        await writer.finishWriting()
        guard writer.status == .completed else {
            throw writer.error ?? NSError(domain: "FlowExporter", code: 3, userInfo: [NSLocalizedDescriptionKey: "写入失败"])
        }
        return outURL
    }

    private func flowBuffer(from a: CVPixelBuffer, to b: CVPixelBuffer, width: Int) -> CVPixelBuffer? {
        guard let smallA = scaled(a, width: width),
              let smallB = scaled(b, width: width) else { return nil }
        let request = VNGenerateOpticalFlowRequest(targetedCVPixelBuffer: smallB, options: [:])
        request.computationAccuracy = .low
        request.outputPixelFormat = kCVPixelFormatType_TwoComponent32Float
        let handler = VNImageRequestHandler(cvPixelBuffer: smallA, options: [:])
        do {
            try handler.perform([request])
        } catch {
            return nil
        }
        return (request.results?.first as? VNPixelBufferObservation)?.pixelBuffer
    }

    private func scaled(_ buffer: CVPixelBuffer, width: Int) -> CVPixelBuffer? {
        let srcW = CVPixelBufferGetWidth(buffer)
        let srcH = CVPixelBufferGetHeight(buffer)
        let ratio = Double(width) / Double(srcW)
        let h = max(Int(Double(srcH) * ratio), 2)
        var out: CVPixelBuffer?
        let attrs: [String: Any] = [
            kCVPixelBufferIOSurfacePropertiesKey as String: [:],
            kCVPixelBufferMetalCompatibilityKey as String: true
        ]
        guard CVPixelBufferCreate(kCFAllocatorDefault, width, h, kCVPixelFormatType_32BGRA, attrs as CFDictionary, &out) == kCVReturnSuccess,
              let dst = out else { return nil }
        let image = CIImage(cvPixelBuffer: buffer)
            .transformed(by: CGAffineTransform(scaleX: ratio, y: ratio))
        ciContext.render(image, to: dst, bounds: CGRect(x: 0, y: 0, width: width, height: h), colorSpace: CGColorSpaceCreateDeviceRGB())
        return dst
    }
}
