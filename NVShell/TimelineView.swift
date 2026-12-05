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
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(Color.white.opacity(0.04))

                    HStack(spacing: 0) {
                        ForEach(0..<12, id: \.self) { i in
                            Rectangle()
                                .fill(Color.white.opacity(i % 3 == 0 ? 0.22 : 0.1))
                                .frame(width: 1)
                            if i < 11 { Spacer(minLength: 0) }
                        }
                    }
                    .padding(.horizontal, 2)

                    Capsule()
                        .fill(Color.purple.opacity(0.45))
                        .frame(width: max(geo.size.width * 0.42, 12), height: 26)
                        .padding(.leading, 6)

                    Rectangle()
                        .fill(Color.red)
                        .frame(width: 2, height: 44)
                        .offset(x: geo.size.width * CGFloat(model.playheadFraction))
                }
                .frame(height: 48)
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { value in
                            let f = min(max(value.location.x / geo.size.width, 0), 1)
                            model.seek(fraction: f)
                        }
                )
            }
            .frame(height: 52)
        }
        .padding(.horizontal, 14)
        .padding(.top, 10)
        .padding(.bottom, 14)
        .background(Color(red: 0.06, green: 0.06, blue: 0.08))
    }
}
