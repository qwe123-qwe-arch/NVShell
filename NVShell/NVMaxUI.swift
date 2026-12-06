import SwiftUI
import PhotosUI

enum NM {
    static let bg = Color(red: 0.015, green: 0.015, blue: 0.02)
    static let panel = Color(red: 0.065, green: 0.068, blue: 0.075)
    static let bar = Color(red: 0.11, green: 0.115, blue: 0.13)
    static let blue = Color(red: 0.17, green: 0.42, blue: 0.95)
    static let green = Color(red: 0.42, green: 0.89, blue: 0.22)
    static let orange = Color(red: 0.96, green: 0.65, blue: 0.13)
    static let red = Color(red: 0.90, green: 0.27, blue: 0.23)
    static let text = Color(white: 0.80)
    static let sub = Color(white: 0.45)
    static let line = Color(white: 0.16)
}

struct NVMaxRootView: View {
    @StateObject private var model = EditorModel()
    @State private var showLegacy = false

    var body: some View {
        NVMaxEditorView(model: model)
            .overlay(alignment: .bottomTrailing) {
                Button { showLegacy = true } label: {
                    Image(systemName: "square.grid.2x2")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 40, height: 40)
                        .background(Circle().fill(Color.white.opacity(0.14)))
                }
                .padding(.trailing, 14)
                .padding(.bottom, 56)
            }
            .fullScreenCover(isPresented: $showLegacy) { ContentView() }
    }
}

struct NVMaxEditorView: View {
    @ObservedObject var model: EditorModel

    @State private var pickerItem: PhotosPickerItem?
    @State private var selectedLayer = 1
    @State private var showPicker = false

    private let layers = ["Root", "Video", "Video", "图像", "文字"]

    var body: some View {
        ZStack {
            NM.bg.ignoresSafeArea()
            VStack(spacing: 0) {
                preview
                toolbar
                layerStrip
                inspector
                Spacer(minLength: 0)
                timeCodeBar
                timeline
                transport
            }
        }
        .photosPicker(isPresented: $showPicker, selection: $pickerItem, matching: .videos)
        .onChange(of: pickerItem) { _, item in
            guard let item else { return }
            Task { await load(item) }
        }
    }

    private var preview: some View {
        ZStack {
            Color.black
            if let player = model.player {
                PlayerView(player: player)
                    .opacity(model.opacity)
                    .scaleEffect(model.scale)
                    .rotationEffect(.degrees(model.rotation))
                    .blur(radius: model.blur)
            } else {
                VStack(spacing: 6) {
                    Image(systemName: "film.stack")
                        .font(.system(size: 30))
                        .foregroundStyle(.white.opacity(0.22))
                    Text("从相册导入一段视频")
                        .font(.system(size: 11))
                        .foregroundStyle(NM.sub)
                }
            }
            cropBox
        }
        .aspectRatio(16.0 / 9.0, contentMode: .fit)
        .frame(maxWidth: .infinity)
        .clipped()
    }

    private var cropBox: some View {
        GeometryReader { g in
            let i: CGFloat = 18
            let w = g.size.width - i * 2
            let h = g.size.height - i * 2
            ZStack {
                Rectangle()
                    .stroke(Color.white.opacity(0.5), style: StrokeStyle(lineWidth: 0.8, dash: [4, 4]))
                    .frame(width: w, height: h)
                corner.position(x: i, y: i)
                corner.position(x: i + w, y: i)
                corner.position(x: i, y: i + h)
                corner.position(x: i + w, y: i + h)
            }
        }
    }

    private var corner: some View {
        ZStack {
            Rectangle().fill(NM.orange).frame(width: 7, height: 2)
            Rectangle().fill(NM.orange).frame(width: 2, height: 7)
        }
        .frame(width: 14, height: 14)
    }

    private var toolbar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 4) {
                tIcon("eye")
                tIcon("lock.fill")
                tChip("Root")
                tChip("Video", on: true)
                tChip("Video", on: true)
                tIcon("plus", tint: NM.red)
                Rectangle().fill(NM.line).frame(width: 1, height: 26)
                tIcon("arrow.uturn.backward")
                tIcon("arrow.uturn.forward")
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 6)
        }
        .background(NM.bar)
    }

    private func tIcon(_ n: String, on: Bool = false, tint: Color = .white) -> some View {
        Image(systemName: n)
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(on ? .white : tint.opacity(0.75))
            .frame(width: 34, height: 30)
            .background(on ? NM.blue : Color.white.opacity(0.05))
            .clipShape(RoundedRectangle(cornerRadius: 4))
    }

    private func tChip(_ s: String, on: Bool = false) -> some View {
        Text(s)
            .font(.system(size: 10, weight: .semibold))
            .foregroundStyle(on ? .white : NM.sub)
            .padding(.horizontal, 9)
            .frame(height: 30)
            .background(on ? NM.blue : Color.white.opacity(0.06))
            .clipShape(RoundedRectangle(cornerRadius: 4))
    }

    private var layerStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(Array(layers.enumerated()), id: \.offset) { i, name in
                    VStack(spacing: 2) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 3).fill(Color.white.opacity(0.08))
                            if i == 0 {
                                Text("Root").font(.system(size: 9, weight: .bold)).foregroundStyle(.white)
                            } else {
                                Image(systemName: i < 3 ? "video.fill" : (i == 3 ? "photo.fill" : "textformat"))
                                    .font(.system(size: 13))
                                    .foregroundStyle(.white.opacity(0.7))
                            }
                        }
                        .frame(width: 46, height: 40)
                        .overlay(
                            RoundedRectangle(cornerRadius: 3)
                                .stroke(selectedLayer == i ? NM.red : Color.white.opacity(0.12), lineWidth: selectedLayer == i ? 1.4 : 0.6)
                        )
                        Text(name)
                            .font(.system(size: 8, weight: .medium))
                            .foregroundStyle(NM.green)
                    }
                    .onTapGesture { selectedLayer = i }
                }
                Button { showPicker = true } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 46, height: 40)
                        .background(NM.red)
                        .clipShape(RoundedRectangle(cornerRadius: 3))
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
        }
        .background(Color.black)
    }

    private var inspector: some View {
        VStack(spacing: 0) {
            HStack(spacing: 6) {
                Image(systemName: "square.stack.3d.up.fill")
                    .font(.system(size: 11))
                    .foregroundStyle(NM.blue)
                Text("Video").font(.system(size: 10, weight: .semibold)).foregroundStyle(NM.text)
                Spacer()
                Text("Transform").font(.system(size: 10)).foregroundStyle(NM.sub)
            }
            .padding(.horizontal, 10)
            .frame(height: 24)
            .background(NM.bar)

            row("scope", "Center", "0.00", "0.00")
            row("timelapse", "Start Point", "0.00", "1.00")
            row("timelapse", "End Point", "1.00", "0.00")
            row("circle.dashed", "Edge Blend", "0.1", "")
            row("arrow.left.arrow.right", "Invert", "Off", "")
            slider("不透明度", $model.opacity)
            slider("缩放", $model.scale, 0.2...4)
            slider("旋转", $model.rotation, -180...180)
            slider("模糊", $model.blur, 0...30)
        }
        .background(NM.panel)
    }

    private func row(_ icon: String, _ name: String, _ v1: String, _ v2: String) -> some View {
        HStack(spacing: 7) {
            Image(systemName: icon).font(.system(size: 10)).foregroundStyle(NM.sub).frame(width: 16)
            Text(name).font(.system(size: 10)).foregroundStyle(NM.text)
            Spacer()
            Text(v1).font(.system(size: 10, design: .monospaced)).foregroundStyle(NM.blue)
            if !v2.isEmpty {
                Text(v2).font(.system(size: 10, design: .monospaced)).foregroundStyle(NM.blue)
            }
        }
        .padding(.horizontal, 10)
        .frame(height: 26)
        .background(Color.white.opacity(0.02))
        .overlay(alignment: .bottom) { Rectangle().fill(NM.line).frame(height: 0.5) }
    }

    private func slider(_ t: String, _ v: Binding<Double>, _ r: ClosedRange<Double> = 0...1) -> some View {
        HStack(spacing: 8) {
            Text(t).font(.system(size: 10)).foregroundStyle(NM.text).frame(width: 44, alignment: .leading)
            Slider(value: v, in: r).tint(NM.blue)
            Text(String(format: "%.2f", v.wrappedValue))
                .font(.system(size: 10, design: .monospaced))
                .foregroundStyle(NM.blue)
                .frame(width: 40, alignment: .trailing)
        }
        .padding(.horizontal, 10)
        .frame(height: 28)
    }

    private var timeCodeBar: some View {
        HStack {
            Text(fmt(0)).foregroundStyle(NM.green)
            Spacer()
            Text(fmt(model.playhead)).foregroundStyle(NM.green)
            Spacer()
            Text(fmt(model.totalDuration)).foregroundStyle(NM.green)
        }
        .font(.system(size: 9, weight: .semibold, design: .monospaced))
        .padding(.horizontal, 10)
        .frame(height: 20)
        .background(Color.black)
        .overlay(alignment: .top) { Rectangle().fill(NM.green.opacity(0.5)).frame(height: 0.5) }
    }

    private var timeline: some View {
        GeometryReader { g in
            let total = max(model.totalDuration, 0.1)
            ZStack(alignment: .leading) {
                Rectangle().fill(Color(white: 0.09))
                if model.clips.isEmpty {
                    Rectangle().fill(NM.green.opacity(0.25)).frame(height: 12)
                } else {
                    ForEach(Array(model.clips.enumerated()), id: \.element.id) { i, clip in
                        let x = g.size.width * CGFloat(model.clipStarts[safe: i] ?? 0) / CGFloat(total)
                        let w = g.size.width * CGFloat(clip.duration / total)
                        Rectangle()
                            .fill(clip.id == model.selectedClipID ? NM.green.opacity(0.85) : NM.green.opacity(0.4))
                            .frame(width: max(w - 1, 3), height: 12)
                            .offset(x: x)
                    }
                }
                Rectangle().fill(Color.white)
                    .frame(width: 1.5, height: 18)
                    .offset(x: g.size.width * CGFloat(model.playheadFraction))
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0).onChanged { v in
                    let f = min(max(v.location.x / g.size.width, 0), 1)
                    model.seek(fraction: f)
                }
            )
        }
        .frame(height: 18)
        .background(Color.black)
    }

    private var transport: some View {
        HStack(spacing: 0) {
            tr("house.fill", 14)
            tr("text.bubble", 14)
            tr("backward.end.fill", 16)
            Button { model.togglePlay() } label: {
                Image(systemName: model.isPlaying ? "pause.fill" : "play.fill")
                    .font(.system(size: 19, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 56, height: 38)
            }
            tr("forward.end.fill", 16)
            tr("seal", 14)
            tr("questionmark", 14)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 4)
        .background(NM.panel)
        .overlay(alignment: .top) { Rectangle().fill(NM.line).frame(height: 0.5) }
    }

    private func tr(_ n: String, _ s: CGFloat) -> some View {
        Image(systemName: n)
            .font(.system(size: s, weight: .medium))
            .foregroundStyle(NM.text)
            .frame(maxWidth: .infinity, minHeight: 38)
    }

    private func fmt(_ x: Double) -> String {
        let s = Int(x.rounded())
        return String(format: "%02d:%02d:%02d", s / 3600, (s / 60) % 60, s % 60)
    }

    private func load(_ item: PhotosPickerItem) async {
        guard let d = try? await item.loadTransferable(type: Data.self) else { return }
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("clip-" + UUID().uuidString + ".mov")
        try? d.write(to: url)
        await MainActor.run { model.setSource(url) }
    }
}
