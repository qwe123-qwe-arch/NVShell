import SwiftUI
import AVFoundation
import Combine

struct NodeItem: Identifiable {
    let id = UUID()
    var name: String
    var color: Color
    var pos: CGPoint
}

extension NodeItem {
    static var defaults: [NodeItem] {
        [
            NodeItem(name: "素材输入", color: .cyan, pos: CGPoint(x: 0.18, y: 0.26)),
            NodeItem(name: "变换", color: .purple, pos: CGPoint(x: 0.48, y: 0.18)),
            NodeItem(name: "模糊", color: .orange, pos: CGPoint(x: 0.48, y: 0.66)),
            NodeItem(name: "合并输出", color: .green, pos: CGPoint(x: 0.80, y: 0.42))
        ]
    }
}

final class EditorModel: ObservableObject {
    @Published var player: AVPlayer?
    @Published var clipName = "未导入素材"
    @Published var duration: Double = 0
    @Published var playhead: Double = 0
    @Published var isPlaying = false

    @Published var opacity: Double = 1
    @Published var scale: Double = 1
    @Published var rotation: Double = 0
    @Published var blur: Double = 0

    @Published var nodes: [NodeItem] = NodeItem.defaults

    var playheadFraction: Double {
        guard duration > 0 else { return 0 }
        return min(max(playhead / duration, 0), 1)
    }

    func setVideo(_ url: URL) {
        let item = AVPlayerItem(url: url)
        let p = AVPlayer(playerItem: item)
        player = p
        clipName = url.lastPathComponent
        Task {
            let asset = AVURLAsset(url: url)
            if let d = try? await asset.load(.duration) {
                await MainActor.run {
                    self.duration = CMTimeGetSeconds(d)
                }
            }
        }
    }

    func togglePlay() {
        guard let player else { return }
        if isPlaying {
            player.pause()
        } else {
            player.play()
        }
        isPlaying.toggle()
    }

    func seek(fraction: Double) {
        guard duration > 0 else { return }
        let t = fraction * duration
        playhead = t
        player?.seek(to: CMTime(seconds: t, preferredTimescale: 600))
    }

    func resetTransforms() {
        opacity = 1
        scale = 1
        rotation = 0
        blur = 0
    }
}

func timeString(_ seconds: Double) -> String {
    guard seconds.isFinite, seconds >= 0 else { return "00:00.0" }
    let m = Int(seconds) / 60
    let s = Int(seconds) % 60
    let tenth = Int((seconds - floor(seconds)) * 10)
    return String(format: "%02d:%02d.%d", m, s, tenth)
}
