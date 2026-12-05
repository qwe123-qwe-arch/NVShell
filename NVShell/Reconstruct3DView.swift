import SwiftUI
import simd

struct Reconstruct3DView: View {
    @ObservedObject var model: EditorModel
    @Environment(\.dismiss) private var dismiss

    @State private var path: [SIMD3<Float>] = []
    @State private var cloud: [SIMD3<Float>] = []
    @State private var running = false
    @State private var progress: Double = 0
    @State private var status = "选一段有平移的镜头再解算"
    @State private var inlier: Double = 0
    @State private var yaw: Float = -0.6
    @State private var pitch: Float = 0.35
    @State private var lastYaw: Float = -0.6
    @State private var lastPitch: Float = 0.35

    private let maxFrames = 90

    var body: some View {
        NavigationStack {
            VStack(spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(Color.black)
                    if path.count >= 2 {
                        Canvas { ctx, size in
                            draw(ctx: &ctx, size: size)
                        }
                    } else {
                        VStack(spacing: 6) {
                            Image(systemName: "cube.transparent")
                                .font(.system(size: 26))
                                .foregroundStyle(.white.opacity(0.35))
                            Text(running ? "解算中 \(Int(progress * 100))%" : "ORB → 本质矩阵 → 三角化")
                                .font(.system(size: 12))
                                .foregroundStyle(.white.opacity(0.45))
                        }
                    }
                }
                .frame(height: 300)
                .padding(.horizontal, 14)
                .gesture(
                    DragGesture()
                        .onChanged { value in
                            yaw = lastYaw + Float(value.translation.width) * 0.01
                            pitch = max(-1.4, min(1.4, lastPitch + Float(value.translation.height) * 0.008))
                        }
                        .onEnded { _ in
                            lastYaw = yaw
                            lastPitch = pitch
                        }
                )

                if running {
                    ProgressView(value: progress)
                        .tint(.cyan)
                        .padding(.horizontal, 14)
                }

                HStack(spacing: 10) {
                    Button {
                        start()
                    } label: {
                        Label("开始 3D 解算", systemImage: "cube.transparent")
                            .font(.system(size: 12, weight: .semibold))
                    }
                    .disabled(model.sourceURL == nil || running)

                    Spacer()

                    if !cloud.isEmpty {
                        Text("\(path.count) 帧位姿 · \(cloud.count) 点")
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundStyle(.white.opacity(0.55))
                    }
                }
                .padding(.horizontal, 14)

                Text(status)
                    .font(.system(size: 11))
                    .foregroundStyle(.white.opacity(0.4))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 14)

                Spacer(minLength: 0)
            }
            .background(Color(white: 0.08))
            .navigationTitle("3D 相机解算")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("关闭") { dismiss() }
                }
            }
        }
    }

    private func start() {
        guard let url = model.sourceURL else { return }
        running = true
        progress = 0
        cloud = []
        path = []
        status = "解算中…"
        let frames = maxFrames
        DispatchQueue.global(qos: .userInitiated).async {
            let raw = NVCameraSolver.reconstructVideo(url.path, maxFrames: frames) { value in
                DispatchQueue.main.async { progress = value }
            }
            guard let result = raw else {
                DispatchQueue.main.async {
                    running = false
                    status = "解算器返回空"
                }
                return
            }
            var newPath: [SIMD3<Float>] = []
            let pv = result.cameraPath
            var i = 0
            while i + 2 < pv.count {
                newPath.append(SIMD3<Float>(pv[i].floatValue, pv[i + 1].floatValue, pv[i + 2].floatValue))
                i += 3
            }
            var newCloud: [SIMD3<Float>] = []
            let cv = result.points
            var j = 0
            while j + 2 < cv.count {
                newCloud.append(SIMD3<Float>(cv[j].floatValue, cv[j + 1].floatValue, cv[j + 2].floatValue))
                j += 3
            }
            DispatchQueue.main.async {
                path = normalize(newPath)
                cloud = normalize(newCloud)
                inlier = result.inlierRatio
                running = false
                if result.framesUsed >= 2 {
                    status = String(format: "内点率 %.0f%% · %@", result.inlierRatio * 100, result.message)
                } else {
                    status = result.message ?? "解算失败"
                }
            }
        }
    }

    private func normalize(_ pts: [SIMD3<Float>]) -> [SIMD3<Float>] {
        guard !pts.isEmpty else { return pts }
        var center = SIMD3<Float>(repeating: 0)
        for p in pts { center += p }
        center /= Float(pts.count)
        var maxR: Float = 0.001
        for p in pts { maxR = max(maxR, simd_length(p - center)) }
        return pts.map { ($0 - center) / maxR }
    }

    private func rotate(_ p: SIMD3<Float>) -> SIMD3<Float> {
        let cy = cos(yaw), sy = sin(yaw)
        let cp = cos(pitch), sp = sin(pitch)
        var v = SIMD3<Float>(p.x * cy + p.z * sy, p.y, -p.x * sy + p.z * cy)
        v = SIMD3<Float>(v.x, v.y * cp - v.z * sp, v.y * sp + v.z * cp)
        return v
    }

    private func project(_ p: SIMD3<Float>, size: CGSize) -> CGPoint {
        let r = rotate(p)
        let scale = min(size.width, size.height) * 0.38
        return CGPoint(x: size.width / 2 + CGFloat(r.x) * scale,
                       y: size.height / 2 - CGFloat(r.y) * scale)
    }

    private func draw(ctx: inout GraphicsContext, size: CGSize) {
        for p in cloud {
            let pt = project(p, size: size)
            guard pt.x > 0, pt.x < size.width, pt.y > 0, pt.y < size.height else { continue }
            let r = CGRect(x: pt.x - 1, y: pt.y - 1, width: 2, height: 2)
            ctx.fill(Path(ellipseIn: r), with: .color(.cyan.opacity(0.35)))
        }

        var pathShape = Path()
        for (idx, p) in path.enumerated() {
            let pt = project(p, size: size)
            if idx == 0 { pathShape.move(to: pt) } else { pathShape.addLine(to: pt) }
        }
        ctx.stroke(pathShape, with: .color(.green), lineWidth: 1.6)

        for p in path {
            let pt = project(p, size: size)
            let r = CGRect(x: pt.x - 3, y: pt.y - 3, width: 6, height: 6)
            ctx.stroke(Path(ellipseIn: r), with: .color(.green.opacity(0.9)), lineWidth: 1)
        }
    }
}
