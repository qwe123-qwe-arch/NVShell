import SwiftUI

struct TimelineView: View {
    @ObservedObject var model: EditorModel

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                Text(model.clipName)
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.55))
                    .lineLimit(1)
                Spacer()
                Text("\(timeString(model.playhead)) / \(timeString(model.duration))")
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.45))
            }

            GeometryReader { geo in
                let total = max(model.totalDuration, 0.1)
                let starts = model.clipStarts
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(Color.white.opacity(0.04))

                    ForEach(Array(model.clips.enumerated()), id: \.element.id) { i, clip in
                        let x = geo.size.width * CGFloat(starts[safe: i] ?? 0) / CGFloat(total)
                        let w = geo.size.width * CGFloat(clip.duration / total)
                        RoundedRectangle(cornerRadius: 5, style: .continuous)
                            .fill(clip.id == model.selectedClipID ? Color.purple.opacity(0.65) : Color.purple.opacity(0.3))
                            .overlay(
                                Text("\(i + 1)")
                                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                                    .foregroundStyle(.white.opacity(0.75))
                            )
                            .frame(width: max(w - 2, 8), height: 30)
                            .offset(x: x + 1)
                            .onTapGesture { model.selectedClipID = clip.id }
                    }

                    Rectangle()
                        .fill(Color.red)
                        .frame(width: 2, height: 42)
                        .offset(x: geo.size.width * CGFloat(model.playheadFraction))
                }
                .frame(height: 42)
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 10)
                        .onChanged { value in
                            let f = min(max(value.location.x / geo.size.width, 0), 1)
                            model.seek(fraction: f)
                        }
                )
            }
            .frame(height: 46)
        }
        .padding(.horizontal, 14)
        .padding(.top, 10)
        .padding(.bottom, 14)
        .background(Color(red: 0.06, green: 0.06, blue: 0.08))
    }
}

extension Array {
    subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}
