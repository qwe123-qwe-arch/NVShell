import SwiftUI
import UIKit

struct PuppetView: View {
    @ObservedObject var model: EditorModel
    @StateObject private var exporter = FlowExporter()

    @State private var pins: [PuppetPin] = []
    @State private var source: UIImage?
    @State private var output: UIImage?
    @State private var revision = 0
    @State private var loading = false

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
                    pins.removeAll()
                    revision += 1
                } label: {
                    Label("清空钉子", systemImage: "xmark.circle")
                        .font(.system(size: 12, weight: .semibold))
                }
                Spacer()
                Button {
                    exportFlow()
                } label: {
                    Label("2× 补帧", systemImage: "speedometer")
                        .font(.system(size: 12, weight: .semibold))
                }
                .disabled(model.sourceURL == nil || exporter.isRunning)
            }
            .padding(.horizontal, 14)

            GeometryReader { geo in
                let rect = fittedRect(in: geo.size)
                ZStack {
                    if let image = output ?? source {
                        Image(uiImage: image)
                            .resizable()
                            .frame(width: rect.width, height: rect.height)
                            .position(x: rect.midX, y: rect.midY)
                    } else {
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(Color.white.opacity(0.05))
                            .frame(width: rect.width, height: rect.height)
                            .overlay(
                                Text(loading ? "取帧中…" : "点「取当前帧」开始")
                                    .font(.system(size: 12))
                                    .foregroundStyle(.white.opacity(0.4))
                            )
                            .position(x: rect.midX, y: rect.midY)
                    }

                    ForEach(pins) { pin in
                        Circle()
                            .stroke(Color.cyan, lineWidth: 2)
                            .background(Circle().fill(Color.cyan.opacity(0.35)))
                            .frame(width: 22, height: 22)
                            .position(
                                x: rect.minX + pin.dst.x * rect.width,
                                y: rect.minY + pin.dst.y * rect.height
                            )
                            .gesture(
                                DragGesture(coordinateSpace: .named("puppet"))
                                    .onChanged { value in
                                        guard let idx = pins.firstIndex(where: { $0.id == pin.id }) else { return }
                                        let nx = (value.location.x - rect.minX) / rect.width
                                        let ny = (value.location.y - rect.minY) / rect.height
                                        pins[idx].dst = CGPoint(x: min(max(nx, -0.1), 1.1),
                                                                y: min(max(ny, -0.1), 1.1))
                                        revision += 1
                                    }
                            )
                    }
                }
                .coordinateSpace(name: "puppet")
                .contentShape(Rectangle())
                .gesture(
                    SpatialTapGesture(coordinateSpace: .named("puppet"))
                        .onEnded { value in
                            guard source != nil else { return }
                            let nx = (value.location.x - rect.minX) / rect.width
                            let ny = (value.location.y - rect.minY) / rect.height
                            guard nx >= 0, nx <= 1, ny >= 0, ny <= 1 else { return }
                            let p = CGPoint(x: nx, y: ny)
                            pins.append(PuppetPin(src: p, dst: p))
                            revision += 1
                        }
                )
            }
            .frame(height: 250)
            .padding(.horizontal, 14)

            VStack(spacing: 5) {
                Text("点画面加钉，拖圆点做变形（\(pins.count) 个钉子）")
                    .font(.system(size: 10))
                    .foregroundStyle(.white.opacity(0.35))

                if exporter.isRunning {
                    ProgressView(value: exporter.progress)
                        .tint(.purple)
                    Text(exporter.status)
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundStyle(.white.opacity(0.5))
                } else if !exporter.status.isEmpty {
                    Text(exporter.status)
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundStyle(.white.opacity(0.5))
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 10)
        }
        .padding(.top, 10)
        .frame(maxHeight: .infinity, alignment: .top)
        .onChange(of: revision) { _, _ in
            refresh()
        }
        .onChange(of: exporter.outputURL) { _, url in
            guard let url else { return }
            model.setVideo(url)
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
                source = image
                pins = []
                if let image {
                    PuppetRenderer.shared?.prepare(image)
                }
                revision += 1
            }
        }
    }

    private func refresh() {
        guard source != nil else { return }
        if pins.isEmpty {
            output = source
            return
        }
        guard let renderer = PuppetRenderer.shared else { return }
        let current = pins
        Task.detached(priority: .userInitiated) {
            let rendered = renderer.render(pins: current)
            await MainActor.run {
                output = rendered
            }
        }
    }

    private func exportFlow() {
        guard let url = model.sourceURL else { return }
        exporter.export(source: url, flowWidth: 640, scale: 2.0)
    }

    private func fittedRect(in size: CGSize) -> CGRect {
        guard let image = source ?? output else {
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
