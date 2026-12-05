import SwiftUI
import UIKit

struct CameraTrackView: View {
    @ObservedObject var model: EditorModel
    @StateObject private var tracker = CameraTracker()

    @State private var frame: UIImage?
    @State private var target: CGPoint?
    @State private var loading = false
    @State private var show3D = false

    var body: some View {
        VStack(spacing: 10) {
            HStack(spacing: 10) {
                Button {
                    grab()
                } label: {
                    Label("取当前帧", systemImage: "photo")
                        .font(.system(size: 12, weight: .semibold))
                }
                Button {
                    guard let url = model.sourceURL else { return }
                    tracker.track(url: url, start: model.playhead, point: target ?? CGPoint(x: 0.5, y: 0.5))
                } label: {
                    Label("开始跟踪", systemImage: "scope")
                        .font(.system(size: 12, weight: .semibold))
                }
                .disabled(model.sourceURL == nil || target == nil || tracker.isRunning)

                Spacer()

                Button {
                    show3D = true
                } label: {
                    Label("3D 解算", systemImage: "cube.transparent")
                        .font(.system(size: 12, weight: .semibold))
                }
                .disabled(model.sourceURL == nil)

                Button {
                    guard let url = model.sourceURL else { return }
                    tracker.stabilize(url: url)
                } label: {
                    Label("导出稳定", systemImage: "wand.and.stars")
                        .font(.system(size: 12, weight: .semibold))
                }
                .disabled(tracker.path.count < 2 || tracker.isRunning)
            }
            .padding(.horizontal, 14)

            GeometryReader { geo in
                let rect = fittedRect(in: geo.size)
                ZStack {
                    if let image = frame {
                        Image(uiImage: image)
                            .resizable()
                            .frame(width: rect.width, height: rect.height)
                            .position(x: rect.midX, y: rect.midY)
                    } else {
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(Color.white.opacity(0.05))
                            .frame(width: rect.width, height: rect.height)
                            .overlay(
                                Text(loading ? "取帧中…" : "取一帧，点画面选跟踪目标")
                                    .font(.system(size: 12))
                                    .foregroundStyle(.white.opacity(0.4))
                            )
                            .position(x: rect.midX, y: rect.midY)
                    }

                    if let target {
                        Rectangle()
                            .stroke(Color.orange, lineWidth: 1.5)
                            .frame(width: rect.width * 0.14, height: rect.height * 0.14)
                            .position(x: rect.minX + target.x * rect.width,
                                      y: rect.minY + target.y * rect.height)
                    }

                    if tracker.path.count > 1 {
                        Path { p in
                            for (i, pt) in tracker.path.enumerated() {
                                let x = rect.minX + pt.x * rect.width
                                let y = rect.minY + pt.y * rect.height
                                if i == 0 {
                                    p.move(to: CGPoint(x: x, y: y))
                                } else {
                                    p.addLine(to: CGPoint(x: x, y: y))
                                }
                            }
                        }
                        .stroke(Color.cyan.opacity(0.85), lineWidth: 1.5)
                    }

                    if let last = tracker.path.last {
                        Circle()
                            .fill(Color.cyan)
                            .frame(width: 8, height: 8)
                            .position(x: rect.minX + last.x * rect.width,
                                      y: rect.minY + last.y * rect.height)
                    }
                }
                .coordinateSpace(name: "track")
                .contentShape(Rectangle())
                .gesture(
                    SpatialTapGesture(coordinateSpace: .named("track"))
                        .onEnded { value in
                            guard frame != nil else { return }
                            let nx = (value.location.x - rect.minX) / rect.width
                            let ny = (value.location.y - rect.minY) / rect.height
                            guard nx >= 0, nx <= 1, ny >= 0, ny <= 1 else { return }
                            target = CGPoint(x: nx, y: ny)
                        }
                )
            }
            .frame(height: 250)
            .padding(.horizontal, 14)

            VStack(spacing: 5) {
                Text("屏幕空间跟踪（2D）：跟踪点位移用于反向补偿，非 3D 解算")
                    .font(.system(size: 10))
                    .foregroundStyle(.white.opacity(0.35))

                if tracker.isRunning {
                    ProgressView(value: tracker.progress)
                        .tint(.cyan)
                }
                if !tracker.status.isEmpty {
                    Text(tracker.status)
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundStyle(.white.opacity(0.5))
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 10)
        }
        .padding(.top, 10)
        .frame(maxHeight: .infinity, alignment: .top)
        .onChange(of: tracker.stabilizedURL) { _, url in
            guard let url else { return }
            model.setVideo(url)
        }
        .sheet(isPresented: $show3D) {
            Reconstruct3DView(model: model)
        }
    }

    private func grab() {
        guard let url = model.sourceURL else { return }
        loading = true
        let time = model.playhead
        Task {
            let image = await FrameGrabber.image(from: url, at: time)
            await MainActor.run {
                loading = false
                frame = image
                target = nil
            }
        }
    }

    private func fittedRect(in size: CGSize) -> CGRect {
        guard let image = frame else {
            return CGRect(x: 0, y: 0, width: size.width, height: size.height)
        }
        let iw = image.size.width
        let ih = image.size.height
        guard iw > 0, ih > 0 else {
            return CGRect(x: 0, y: 0, width: size.width, height: size.height)
        }
        let scale = min(size.width / iw, size.height / ih)
        let w = iw * scale
        let h = ih * scale
        return CGRect(x: (size.width - w) / 2, y: (size.height - h) / 2, width: w, height: h)
    }
}
