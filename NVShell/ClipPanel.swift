import SwiftUI

struct ClipPanel: View {
    @ObservedObject var model: EditorModel

    @State private var inV: Double = 0
    @State private var outV: Double = 1
    @State private var speedV: Double = 1

    private var selected: Clip? {
        guard let id = model.selectedClipID else { return nil }
        return model.clips.first { $0.id == id }
    }

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                Text("剪辑")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(.white)
                Text("\(model.clips.count) 段 · \(timeString(model.totalDuration))")
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.45))
                Spacer()
                Button {
                    model.splitAtPlayhead()
                } label: {
                    Label("分割", systemImage: "scissors")
                        .font(.system(size: 11, weight: .semibold))
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                        .background(Color.white.opacity(0.1))
                        .foregroundStyle(.white)
                        .clipShape(Capsule())
                }
                .disabled(model.clips.isEmpty)

                Button {
                    model.deleteSelectedClip()
                } label: {
                    Label("删除段", systemImage: "trash")
                        .font(.system(size: 11, weight: .semibold))
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                        .background(Color.red.opacity(0.25))
                        .foregroundStyle(.white)
                        .clipShape(Capsule())
                }
                .disabled(model.clips.count < 2)
            }
            .padding(.horizontal, 14)

            if let clip = selected {
                VStack(spacing: 4) {
                    sliderRow(title: "入点", value: $inV, range: 0...max(0.1, clip.outPoint - 0.2), suffix: "s") {
                        model.updateClip(id: clip.id, inPoint: inV)
                    }
                    sliderRow(title: "出点", value: $outV, range: (clip.inPoint + 0.2)...max(clip.inPoint + 0.3, model.sourceMaxDuration), suffix: "s") {
                        model.updateClip(id: clip.id, outPoint: outV)
                    }
                    sliderRow(title: "变速", value: $speedV, range: 0.25...4, suffix: "×") {
                        model.updateClip(id: clip.id, speed: speedV)
                    }
                }
                .padding(.horizontal, 14)
            }

            HStack(spacing: 8) {
                Text("转场")
                    .font(.system(size: 11))
                    .foregroundStyle(.white.opacity(0.6))
                Slider(value: Binding(
                    get: { model.transition },
                    set: { model.transition = $0 }
                ), in: 0...1.0, step: 0.05, onEditingChanged: { editing in
                    if !editing { model.setTransition(model.transition) }
                })
                .tint(.cyan)
                Text(String(format: "%.2fs", model.transition))
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.5))
            }
            .padding(.horizontal, 14)

            HStack(spacing: 10) {
                Button {
                    model.exportVideo()
                } label: {
                    Label("导出视频", systemImage: "square.and.arrow.up")
                        .font(.system(size: 12, weight: .semibold))
                }
                .disabled(model.busy || model.clips.isEmpty)

                Spacer()

                if model.busy {
                    ProgressView().tint(.cyan)
                }
            }
            .padding(.horizontal, 14)

            if !model.status.isEmpty {
                Text(model.status)
                    .font(.system(size: 10))
                    .foregroundStyle(.white.opacity(0.45))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 14)
            }

            Spacer(minLength: 0)
        }
        .padding(.top, 8)
        .frame(maxHeight: .infinity, alignment: .top)
        .onAppear { sync() }
        .onChange(of: model.selectedClipID) { _, _ in sync() }
        .onChange(of: model.clips) { _, _ in sync() }
    }

    private func sync() {
        guard let clip = selected else { return }
        inV = clip.inPoint
        outV = clip.outPoint
        speedV = clip.speed
    }

    private func sliderRow(title: String, value: Binding<Double>, range: ClosedRange<Double>, suffix: String, onEnd: @escaping () -> Void) -> some View {
        HStack(spacing: 8) {
            Text(title)
                .font(.system(size: 10))
                .foregroundStyle(.white.opacity(0.55))
                .frame(width: 30, alignment: .leading)
            Slider(value: value, in: range, onEditingChanged: { editing in
                if !editing { onEnd() }
            })
            .tint(.purple)
            Text(String(format: suffix == "×" ? "%.2f×" : "%.2fs", value.wrappedValue))
                .font(.system(size: 10, design: .monospaced))
                .foregroundStyle(.white.opacity(0.5))
                .frame(width: 52, alignment: .trailing)
        }
    }
}
