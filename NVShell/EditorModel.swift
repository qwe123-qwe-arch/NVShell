import SwiftUI
import AVFoundation
import Combine

struct Keyframe: Identifiable {
    let id = UUID()
    var t: Double
    var v: Double
}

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
    @Published var sourceURL: URL?
    @Published var clipName = "未导入素材"
    @Published var duration: Double = 0
    @Published var playhead: Double = 0
    @Published var isPlaying = false

    @Published var opacity: Double = 1
    @Published var scale: Double = 1
    @Published var rotation: Double = 0
    @Published var blur: Double = 0

    @Published var nodes: [NodeItem] = NodeItem.defaults

    @Published var keyframes: [Keyframe] = [
        Keyframe(t: 0, v: 1.0),
        Keyframe(t: 2.0, v: 0.35),
        Keyframe(t: 4.5, v: 0.9)
    ]
    @Published var curveChannel = 0

    var playheadFraction: Double {
        guard duration > 0 else { return 0 }
        return min(max(playhead / duration, 0), 1)
    }

    func setSource(_ url: URL) {
        sourceURL = url
        setVideo(url)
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
        applyCurve(at: t)
    }

    func normalizedValue(at t: Double) -> Double {
        let ks = keyframes.sorted { $0.t < $1.t }
        guard !ks.isEmpty else { return 1 }
        if t <= ks[0].t { return ks[0].v }
        if t >= ks[ks.count - 1].t { return ks[ks.count - 1].v }
        for i in 0..<(ks.count - 1) {
            let a = ks[i]
            let b = ks[i + 1]
            if t >= a.t && t <= b.t {
                let span = max(b.t - a.t, 0.0001)
                let u = (t - a.t) / span
                let p0 = ks[max(i - 1, 0)].v
                let p1 = a.v
                let p2 = b.v
                let p3 = ks[min(i + 2, ks.count - 1)].v
                let u2 = u * u
                let u3 = u2 * u
                let v = 0.5 * ((2 * p1) + (-p0 + p2) * u + (2 * p0 - 5 * p1 + 4 * p2 - p3) * u2 + (-p0 + 3 * p1 - 3 * p2 + p3) * u3)
                return min(max(v, 0), 1)
            }
        }
        return ks[ks.count - 1].v
    }

    func applyCurve(at t: Double) {
        guard keyframes.count >= 2 else { return }
        let v = normalizedValue(at: t)
        switch curveChannel {
        case 0: opacity = v
        case 1: scale = 0.2 + v * 1.8
        case 2: rotation = -180 + v * 360
        default: blur = v * 20
        }
    }

    func addKeyframeAtPlayhead() {
        let v = normalizedValue(at: playhead)
        keyframes.append(Keyframe(t: playhead, v: v))
        keyframes.sort { $0.t < $1.t }
    }

    func syncPlayhead() {
        guard let player else { return }
        let t = CMTimeGetSeconds(player.currentTime())
        if t.isFinite {
            playhead = t
        }
        isPlaying = player.rate != 0
        applyCurve(at: playhead)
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
