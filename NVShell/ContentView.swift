import SwiftUI
import PhotosUI
import AVFoundation
import UIKit
import Combine

struct ContentView: View {
    @StateObject private var model = EditorModel()
    @State private var pickerItem: PhotosPickerItem?
    @State private var tab = 0

    var body: some View {
        ZStack {
            Color(red: 0.05, green: 0.05, blue: 0.07).ignoresSafeArea()
            VStack(spacing: 0) {
                topBar
                preview
                panelPicker
                panel
                TimelineView(model: model)
            }
        }
        .onChange(of: pickerItem) { _, item in
            guard let item else { return }
            Task { await load(item) }
        }
        .onReceive(Timer.publish(every: 0.05, on: .main, in: .common).autoconnect()) { _ in
            if model.isPlaying {
                model.syncPlayhead()
            }
        }
    }

    private var topBar: some View {
        HStack(spacing: 12) {
            Text("NV Shell")
                .font(.system(size: 17, weight: .heavy, design: .rounded))
                .foregroundStyle(.white)
            Text("移植界面演示")
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(.white.opacity(0.4))
            Spacer()
            PhotosPicker(selection: $pickerItem, matching: .videos) {
                Label("导入", systemImage: "plus.square")
                    .font(.system(size: 13, weight: .semibold))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Color.purple.opacity(0.35))
                    .foregroundStyle(.white)
                    .clipShape(Capsule())
            }
            Button {
                model.togglePlay()
            } label: {
                Image(systemName: model.isPlaying ? "pause.fill" : "play.fill")
                    .font(.system(size: 14, weight: .bold))
                    .frame(width: 34, height: 30)
                    .background(Color.white.opacity(0.1))
                    .foregroundStyle(.white)
                    .clipShape(Capsule())
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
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
                VStack(spacing: 8) {
                    Image(systemName: "film.stack")
                        .font(.system(size: 34))
                        .foregroundStyle(.white.opacity(0.25))
                    Text("从相册导入一段视频")
                        .font(.system(size: 12))
                        .foregroundStyle(.white.opacity(0.35))
                }
            }
        }
        .frame(height: 220)
        .clipped()
    }

    private var panelPicker: some View {
        Picker("", selection: $tab) {
            Text("节点").tag(0)
            Text("参数").tag(1)
            Text("特效").tag(2)
            Text("曲线").tag(3)
            Text("木偶").tag(4)
            Text("跟踪").tag(5)
            Text("留言").tag(6)
        }
        .pickerStyle(.segmented)
        .padding(.horizontal, 14)
        .padding(.top, 10)
    }

    @ViewBuilder
    private var panel: some View {
        switch tab {
        case 0:
            NodeGraphView(model: model)
        case 1:
            ParamPanel(model: model)
        case 2:
            EffectsPanel(model: model)
        case 3:
            CurveEditorView(model: model)
        case 4:
            PuppetView(model: model)
        case 5:
            CameraTrackView(model: model)
        default:
            BoardView()
        }
    }

    private func load(_ item: PhotosPickerItem) async {
        guard let data = try? await item.loadTransferable(type: Data.self) else { return }
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("clip-\(UUID().uuidString).mov")
        try? data.write(to: url)
        await MainActor.run {
            model.setSource(url)
        }
    }
}

struct PlayerView: UIViewRepresentable {
    let player: AVPlayer

    func makeUIView(context: Context) -> PlayerUIView {
        let v = PlayerUIView()
        v.playerLayer.player = player
        return v
    }

    func updateUIView(_ uiView: PlayerUIView, context: Context) {
        uiView.playerLayer.player = player
    }
}

final class PlayerUIView: UIView {
    override class var layerClass: AnyClass { AVPlayerLayer.self }
    var playerLayer: AVPlayerLayer { layer as! AVPlayerLayer }

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .black
        playerLayer.videoGravity = .resizeAspect
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}
