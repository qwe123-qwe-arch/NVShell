import SwiftUI
import AVFoundation
import Combine
import Photos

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

struct Clip: Identifiable, Equatable {
    var id = UUID()
    var inPoint: Double
    var outPoint: Double
    var speed: Double = 1.0

    var duration: Double { max(0.1, (outPoint - inPoint) / max(0.05, speed)) }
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

    @Published var clips: [Clip] = []
    @Published var transition: Double = 0.3
    @Published var selectedClipID: UUID?
    @Published var waveform: [Float] = []
    @Published var envelope: [Float] = Array(repeating: 1.0, count: 9)
    @Published var status = ""
    @Published var busy = false

    private var sourceDuration: Double = 0

    var sourceMaxDuration: Double { sourceDuration }

    var playheadFraction: Double {
        guard duration > 0 else { return 0 }
        return min(max(playhead / duration, 0), 1)
    }

    var effectiveTransition: Double {
        guard clips.count > 1 else { return 0 }
        let minDur = clips.map { $0.duration }.min() ?? 0
        return min(transition, minDur * 0.45)
    }

    var totalDuration: Double {
        guard !clips.isEmpty else { return 0 }
        let sum = clips.reduce(0) { $0 + $1.duration }
        return max(0.1, sum - Double(clips.count - 1) * effectiveTransition)
    }

    var clipStarts: [Double] {
        var t = 0.0
        var out: [Double] = []
        for c in clips {
            out.append(t)
            t += c.duration - effectiveTransition
        }
        return out
    }

    func setSource(_ url: URL) {
        sourceURL = url
        clipName = url.lastPathComponent
        Task {
            let asset = AVURLAsset(url: url)
            let d = (try? await asset.load(.duration)).map { CMTimeGetSeconds($0) } ?? 0
            await MainActor.run {
                self.sourceDuration = max(0.5, d)
                self.clips = [Clip(inPoint: 0, outPoint: max(0.5, d))]
                self.selectedClipID = self.clips.first?.id
                self.playhead = 0
                self.rebuild()
            }
            await self.buildWaveform(url: url)
        }
    }

    func setVideo(_ url: URL) {
        setSource(url)
    }

    func rebuild() {
        guard let url = sourceURL, !clips.isEmpty else { return }
        let asset = AVURLAsset(url: url)
        guard let srcVideo = asset.tracks(withMediaType: .video).first else { return }
        let srcAudio = asset.tracks(withMediaType: .audio).first

        let comp = AVMutableComposition()
        guard let vA = comp.addMutableTrack(withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid),
              let vB = comp.addMutableTrack(withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid) else { return }
        let aA = comp.addMutableTrack(withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid)
        let aB = comp.addMutableTrack(withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid)

        let t = effectiveTransition
        var starts: [Double] = []
        var cursor = 0.0

        for (i, clip) in clips.enumerated() {
            starts.append(cursor)
            let srcRange = CMTimeRange(
                start: CMTime(seconds: clip.inPoint, preferredTimescale: 600),
                duration: CMTime(seconds: max(0.05, clip.outPoint - clip.inPoint), preferredTimescale: 600))
            let at = CMTime(seconds: cursor, preferredTimescale: 600)
            let vTrack = (i % 2 == 0) ? vA : vB
            try? vTrack.insertTimeRange(srcRange, of: srcVideo, at: at)
            vTrack.scaleTimeRange(CMTimeRange(start: at, duration: srcRange.duration),
                                  toDuration: CMTime(seconds: clip.duration, preferredTimescale: 600))

            if let srcAudio, let aTrack = (i % 2 == 0) ? aA : aB {
                try? aTrack.insertTimeRange(srcRange, of: srcAudio, at: at)
                aTrack.scaleTimeRange(CMTimeRange(start: at, duration: srcRange.duration),
                                      toDuration: CMTime(seconds: clip.duration, preferredTimescale: 600))
            }
            cursor += clip.duration - t
        }

        let transform = srcVideo.preferredTransform
        let natural = srcVideo.naturalSize
        let transformed = CGRect(origin: .zero, size: natural).applying(transform)
        let renderSize = CGSize(width: max(2, abs(transformed.width)), height: max(2, abs(transformed.height)))
        let fps = min(max(srcVideo.nominalFrameRate, 24), 60)

        let vc = AVMutableVideoComposition()
        vc.renderSize = renderSize
        vc.frameDuration = CMTime(value: 1, timescale: CMTimeScale(fps.rounded()))

        var instructions: [AVMutableVideoCompositionInstruction] = []
        for i in 0..<clips.count {
            let start = starts[i]
            let nextStart = (i + 1 < clips.count) ? starts[i + 1] : start + clips[i].duration
            let instr = AVMutableVideoCompositionInstruction()
            instr.timeRange = CMTimeRange(
                start: CMTime(seconds: start, preferredTimescale: 600),
                duration: CMTime(seconds: max(0.04, nextStart - start), preferredTimescale: 600))

            let vTrack = (i % 2 == 0) ? vA : vB
            let li = AVMutableVideoCompositionLayerInstruction(assetTrack: vTrack)
            li.setTransform(transform, at: CMTime(seconds: start, preferredTimescale: 600))
            if i > 0 && t > 0.01 {
                li.setOpacityRamp(fromStartOpacity: 0, toEndOpacity: 1,
                                  timeRange: CMTimeRange(start: CMTime(seconds: start, preferredTimescale: 600),
                                                         duration: CMTime(seconds: t, preferredTimescale: 600)))
            }
            instr.layerInstructions.append(li)

            if i > 0 && t > 0.01 {
                let prevTrack = (i % 2 == 0) ? vB : vA
                let prev = AVMutableVideoCompositionLayerInstruction(assetTrack: prevTrack)
                prev.setTransform(transform, at: CMTime(seconds: start, preferredTimescale: 600))
                prev.setOpacityRamp(fromStartOpacity: 1, toEndOpacity: 0,
                                    timeRange: CMTimeRange(start: CMTime(seconds: start, preferredTimescale: 600),
                                                           duration: CMTime(seconds: t, preferredTimescale: 600)))
                instr.layerInstructions.append(prev)
            }
            instructions.append(instr)
        }
        vc.instructions = instructions

        let total = totalDuration
        var params: [AVMutableAudioMixInputParameters] = []
        for track in [aA, aB].compactMap({ $0 }) {
            let p = AVMutableAudioMixInputParameters(track: track)
            let step = total / Double(envelope.count - 1)
            for k in 0..<(envelope.count - 1) {
                p.setVolumeRamp(fromStartVolume: envelope[k], toEndVolume: envelope[k + 1],
                                timeRange: CMTimeRange(start: CMTime(seconds: Double(k) * step, preferredTimescale: 600),
                                                       duration: CMTime(seconds: step, preferredTimescale: 600)))
            }
            params.append(p)
        }
        let mix = AVMutableAudioMix()
        mix.inputParameters = params

        store(composition: comp, video: vc, audio: mix)

        let item = AVPlayerItem(asset: comp)
        item.videoComposition = vc
        item.audioMix = mix
        item.audioTimePitchAlgorithm = .spectral

        let p = AVPlayer(playerItem: item)
        player = p
        duration = total
        playhead = min(playhead, total)
        p.seek(to: CMTime(seconds: playhead, preferredTimescale: 600))
        isPlaying = false
        objectWillChange.send()
    }

    func splitAtPlayhead() {
        guard !clips.isEmpty else { return }
        let starts = clipStarts
        for i in 0..<clips.count {
            let s = starts[i]
            let e = s + clips[i].duration
            if playhead > s + 0.08 && playhead < e - 0.08 {
                let cut = clips[i].inPoint + (playhead - s) * clips[i].speed
                guard cut > clips[i].inPoint + 0.05, cut < clips[i].outPoint - 0.05 else { return }
                var a = clips[i]
                a.outPoint = cut
                var b = clips[i]
                b.id = UUID()
                b.inPoint = cut
                clips[i] = a
                clips.insert(b, at: i + 1)
                selectedClipID = b.id
                rebuild()
                return
            }
        }
    }

    func deleteSelectedClip() {
        guard let id = selectedClipID, clips.count > 1,
              let idx = clips.firstIndex(where: { $0.id == id }) else { return }
        clips.remove(at: idx)
        selectedClipID = clips.first?.id
        rebuild()
    }

    func updateClip(id: UUID, inPoint: Double? = nil, outPoint: Double? = nil, speed: Double? = nil) {
        guard let idx = clips.firstIndex(where: { $0.id == id }) else { return }
        if let inPoint { clips[idx].inPoint = max(0, min(inPoint, clips[idx].outPoint - 0.2)) }
        if let outPoint { clips[idx].outPoint = max(clips[idx].inPoint + 0.2, min(outPoint, sourceDuration)) }
        if let speed { clips[idx].speed = max(0.25, min(4, speed)) }
        rebuild()
    }

    func setTransition(_ value: Double) {
        transition = max(0, min(1.5, value))
        rebuild()
    }

    func clip(at timelineTime: Double) -> (index: Int, clip: Clip)? {
        let starts = clipStarts
        for i in 0..<clips.count {
            let s = starts[i]
            let e = s + clips[i].duration
            if timelineTime >= s && timelineTime < e { return (i, clips[i]) }
        }
        return clips.isEmpty ? nil : (clips.count - 1, clips[clips.count - 1])
    }

    func togglePlay() {
        guard let player else { return }
        if isPlaying {
            player.pause()
        } else {
            if playhead >= duration - 0.03 {
                seek(fraction: 0)
            }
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

    private func buildWaveform(url: URL) async {
        let asset = AVURLAsset(url: url)
        guard let track = asset.tracks(withMediaType: .audio).first else { return }
        let peaks: [Float] = await Task.detached(priority: .utility) {
            guard let reader = try? AVAssetReader(asset: asset) else { return [] }
            let settings: [String: Any] = [
                AVFormatIDKey: kAudioFormatLinearPCM,
                AVLinearPCMBitDepthKey: 16,
                AVLinearPCMIsFloatKey: false,
                AVLinearPCMIsBigEndianKey: false,
                AVLinearPCMIsNonInterleaved: false
            ]
            let output = AVAssetReaderTrackOutput(track: track, outputSettings: settings)
            guard reader.canAdd(output) else { return [] }
            reader.add(output)
            reader.startReading()
            var values: [Float] = []
            while let buf = output.copyNextSampleBuffer(), let block = CMSampleBufferGetDataBuffer(buf) {
                var length = 0
                var ptr: UnsafeMutablePointer<Int8>?
                CMBlockBufferGetDataPointer(block, atOffset: 0, lengthAtOffsetOut: nil, totalLengthOut: &length, dataPointerOut: &ptr)
                guard let ptr else { continue }
                let count = length / 2
                ptr.withMemoryRebound(to: Int16.self, capacity: count) { p in
                    var i = 0
                    while i < count {
                        values.append(Float(abs(Int32(p[i]))) / 32768.0)
                        i += 16
                    }
                }
            }
            guard !values.isEmpty else { return [] }
            let buckets = 240
            var out: [Float] = []
            let per = max(1, values.count / buckets)
            for b in 0..<buckets {
                let s = b * per
                let e = min(values.count, s + per)
                guard s < e else { out.append(0); continue }
                var peak: Float = 0
                for i in s..<e { peak = max(peak, values[i]) }
                out.append(peak)
            }
            return out
        }.value
        await MainActor.run { self.waveform = peaks }
    }

    func exportVideo() {
        guard let comp = sourceComposition(), let vc = sourceVideoComposition() else {
            status = "还没有可导出的时间线"
            return
        }
        busy = true
        status = "导出中…"
        let out = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("NVShell-\(Int(Date().timeIntervalSince1970)).mp4")
        guard let session = AVAssetExportSession(asset: comp, presetName: AVAssetExportPresetHighestQuality) else {
            busy = false
            status = "导出器创建失败"
            return
        }
        session.outputURL = out
        session.outputFileType = .mp4
        session.videoComposition = vc
        session.audioMix = sourceAudioMix()
        session.exportAsynchronously {
            DispatchQueue.main.async {
                if session.status == .completed {
                    PHPhotoLibrary.requestAuthorization(for: .addOnly) { state in
                        guard state == .authorized || state == .limited else {
                            DispatchQueue.main.async {
                                self.busy = false
                                self.status = "已导出到文件 App：\(out.lastPathComponent)"
                            }
                            return
                        }
                        PHPhotoLibrary.shared().performChanges({
                            PHAssetChangeRequest.creationRequestForAssetFromVideo(atFileURL: out)
                        }) { ok, _ in
                            DispatchQueue.main.async {
                                self.busy = false
                                self.status = ok ? "已保存到相册：\(out.lastPathComponent)" : "已导出到文件 App：\(out.lastPathComponent)"
                            }
                        }
                    }
                } else {
                    self.busy = false
                    self.status = "导出失败：\(session.error?.localizedDescription ?? "未知错误")"
                }
            }
        }
    }

    func exportAudio() {
        guard let comp = sourceComposition() else {
            status = "没有音轨可导出"
            return
        }
        busy = true
        status = "分离音轨中…"
        let out = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("NVShell-audio-\(Int(Date().timeIntervalSince1970)).m4a")
        guard let session = AVAssetExportSession(asset: comp, presetName: AVAssetExportPresetAppleM4A) else {
            busy = false
            status = "音轨导出器创建失败"
            return
        }
        session.outputURL = out
        session.outputFileType = .m4a
        session.audioMix = sourceAudioMix()
        session.exportAsynchronously {
            DispatchQueue.main.async {
                self.busy = false
                if session.status == .completed {
                    self.status = "音轨已导出：\(out.lastPathComponent)"
                } else {
                    self.status = "音轨导出失败：\(session.error?.localizedDescription ?? "未知错误")"
                }
            }
        }
    }

    private var cachedComposition: AVMutableComposition?
    private var cachedVideoComposition: AVVideoComposition?
    private var cachedAudioMix: AVAudioMix?

    func sourceComposition() -> AVMutableComposition? {
        cachedComposition
    }

    func sourceVideoComposition() -> AVVideoComposition? {
        cachedVideoComposition
    }

    func sourceAudioMix() -> AVAudioMix? {
        cachedAudioMix
    }

    func store(composition: AVMutableComposition, video: AVVideoComposition, audio: AVAudioMix) {
        cachedComposition = composition
        cachedVideoComposition = video
        cachedAudioMix = audio
    }
}

func timeString(_ seconds: Double) -> String {
    guard seconds.isFinite, seconds >= 0 else { return "00:00.0" }
    let m = Int(seconds) / 60
    let s = Int(seconds) % 60
    let tenth = Int((seconds - floor(seconds)) * 10)
    return String(format: "%02d:%02d.%d", m, s, tenth)
}
