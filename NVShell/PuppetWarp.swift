import SwiftUI
import Metal
import MetalKit
import UIKit
import AVFoundation

struct PuppetPin: Identifiable {
    let id = UUID()
    var src: CGPoint
    var dst: CGPoint
}

final class PuppetRenderer {
    static let shared = PuppetRenderer()

    private let device: MTLDevice
    private let queue: MTLCommandQueue
    private let pipeline: MTLRenderPipelineState
    private let loader: MTKTextureLoader
    private let grid = 32
    private var cachedTexture: MTLTexture?
    private var cachedSize = CGSize.zero

    private init?() {
        guard let dev = MTLCreateSystemDefaultDevice(),
              let cmd = dev.makeCommandQueue() else { return nil }

        let source = """
        #include <metal_stdlib>
        using namespace metal;

        struct VIn {
            float2 pos;
            float2 uv;
        };

        struct VOut {
            float4 position [[position]];
            float2 uv;
        };

        vertex VOut puppet_vertex(const device VIn *verts [[buffer(0)]],
                                  uint vid [[vertex_id]]) {
            VOut out;
            float2 p = verts[vid].pos;
            out.position = float4(p.x * 2.0 - 1.0, 1.0 - p.y * 2.0, 0.0, 1.0);
            out.uv = verts[vid].uv;
            return out;
        }

        fragment float4 puppet_fragment(VOut in [[stage_in]],
                                        texture2d<float> tex [[texture(0)]]) {
            constexpr sampler s(coord::normalized, filter::linear, address::clamp_to_edge);
            return tex.sample(s, in.uv);
        }
        """

        guard let lib = try? dev.makeLibrary(source: source, options: nil),
              let vfn = lib.makeFunction(name: "puppet_vertex"),
              let ffn = lib.makeFunction(name: "puppet_fragment") else { return nil }

        let desc = MTLRenderPipelineDescriptor()
        desc.vertexFunction = vfn
        desc.fragmentFunction = ffn
        desc.colorAttachments[0].pixelFormat = .bgra8Unorm

        guard let ps = try? dev.makeRenderPipelineState(descriptor: desc) else { return nil }

        device = dev
        queue = cmd
        pipeline = ps
        loader = MTKTextureLoader(device: dev)
    }

    var imageSize: CGSize { cachedSize }

    func prepare(_ image: UIImage) {
        guard let cg = image.cgImage else { return }
        cachedTexture = try? loader.newTexture(cgImage: cg, options: [.SRGB: false])
        cachedSize = CGSize(width: cg.width, height: cg.height)
    }

    func render(pins: [PuppetPin]) -> UIImage? {
        guard let texture = cachedTexture else { return nil }
        let width = Int(cachedSize.width)
        let height = Int(cachedSize.height)
        guard width > 1, height > 1 else { return nil }

        let n = grid
        let step = 1.0 / Double(n)
        var verts: [Float] = []
        verts.reserveCapacity((n + 1) * (n + 1) * 4)

        for j in 0...n {
            for i in 0...n {
                let u = Double(i) * step
                let v = Double(j) * step
                var dx = 0.0
                var dy = 0.0
                var wsum = 0.0
                for pin in pins {
                    let px = Double(pin.src.x)
                    let py = Double(pin.src.y)
                    let ddx = u - px
                    let ddy = v - py
                    let w = 1.0 / (ddx * ddx + ddy * ddy + 0.0008)
                    dx += Double(pin.dst.x - pin.src.x) * w
                    dy += Double(pin.dst.y - pin.src.y) * w
                    wsum += w
                }
                var du = u
                var dv = v
                if wsum > 0 {
                    du = u + dx / wsum
                    dv = v + dy / wsum
                }
                du = min(max(du, -0.3), 1.3)
                dv = min(max(dv, -0.3), 1.3)
                verts.append(Float(du))
                verts.append(Float(dv))
                verts.append(Float(u))
                verts.append(Float(v))
            }
        }

        var indices: [UInt16] = []
        indices.reserveCapacity(n * n * 6)
        for j in 0..<n {
            for i in 0..<n {
                let a = UInt16(j * (n + 1) + i)
                let b = UInt16(j * (n + 1) + i + 1)
                let c = UInt16((j + 1) * (n + 1) + i)
                let d = UInt16((j + 1) * (n + 1) + i + 1)
                indices.append(contentsOf: [a, b, c, b, d, c])
            }
        }

        let desc = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm, width: width, height: height, mipmapped: false)
        desc.usage = [.renderTarget, .shaderRead]
        desc.storageMode = .shared
        guard let outTexture = device.makeTexture(descriptor: desc) else { return nil }

        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = outTexture
        pass.colorAttachments[0].loadAction = .clear
        pass.colorAttachments[0].storeAction = .store
        pass.colorAttachments[0].clearColor = MTLClearColorMake(0, 0, 0, 1)

        guard let vertexBuffer = verts.withUnsafeBytes({ raw in
                  device.makeBuffer(bytes: raw.baseAddress!, length: raw.count, options: .storageModeShared)
              }),
              let indexBuffer = indices.withUnsafeBytes({ raw in
                  device.makeBuffer(bytes: raw.baseAddress!, length: raw.count, options: .storageModeShared)
              }),
              let cmd = queue.makeCommandBuffer(),
              let enc = cmd.makeRenderCommandEncoder(descriptor: pass) else { return nil }

        enc.setRenderPipelineState(pipeline)
        enc.setVertexBuffer(vertexBuffer, offset: 0, index: 0)
        enc.setFragmentTexture(texture, index: 0)
        enc.drawIndexedPrimitives(
            type: .triangle,
            indexCount: indices.count,
            indexType: .uint16,
            indexBuffer: indexBuffer,
            indexBufferOffset: 0
        )
        enc.endEncoding()
        cmd.commit()
        cmd.waitUntilCompleted()

        let bytesPerRow = width * 4
        var data = [UInt8](repeating: 0, count: bytesPerRow * height)
        data.withUnsafeMutableBytes { raw in
            outTexture.getBytes(raw.baseAddress!,
                                bytesPerRow: bytesPerRow,
                                from: MTLRegionMake2D(0, 0, width, height),
                                mipmapLevel: 0)
        }
        guard let ctx = CGContext(data: &data, width: width, height: height, bitsPerComponent: 8,
                                  bytesPerRow: bytesPerRow, space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue),
              let outCG = ctx.makeImage() else { return nil }
        return UIImage(cgImage: outCG)
    }
}

enum FrameGrabber {
    static func image(from url: URL, at seconds: Double) async -> UIImage? {
        let asset = AVURLAsset(url: url)
        let gen = AVAssetImageGenerator(asset: asset)
        gen.appliesPreferredTrackTransform = true
        gen.requestedTimeToleranceBefore = .zero
        gen.requestedTimeToleranceAfter = .zero
        if let result = try? await gen.image(at: CMTime(seconds: seconds, preferredTimescale: 600)) {
            return UIImage(cgImage: result.image)
        }
        return nil
    }
}
