import SwiftUI

struct AudioPanel: View {
    @ObservedObject var model: EditorModel

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                Text("音频")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(.white)
                Text(model.waveform.isEmpty ? "无波形" : "\(model.waveform.count) 采样")
                    .font(.system(size: 10))
                    .foregroundStyle(.white.opacity(0.4))
                Spacer()
                Button {
                    model.exportAudio()
                } label: {
                    Label("分离音轨", systemImage: "music.note.list")
                        .font(.system(size: 11, weight: .semibold))
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                        .background(Color.green.opacity(0.25))
                        .foregroundStyle(.white)
                        .clipShape(Capsule())
                }
                .disabled(model.busy || model.clips.isEmpty)
            }
            .padding(.horizontal, 14)

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(Color.white.opacity(0.04))

                    let count = max(model.waveform.count, 1)
                    let barW = geo.size.width / CGFloat(count)
                    ForEach(0..<count, id: \.self) { i in
                        let v = model.waveform.isEmpty ? 0 : CGFloat(model.waveform[min(i, model.waveform.count - 1)])
                        Rectangle()
                            .fill(Color.green.opacity(0.55))
                            .frame(width: max(barW - 0.6, 0.6), height: max(2, v * geo.size.height * 0.9))
                            .offset(x: CGFloat(i) * barW, y: 0)
                    }

                    Rectangle()
                        .fill(Color.red)
                        .frame(width: 1.5, height: geo.size.height)
                        .offset(x: geo.size.width * CGFloat(model.playheadFraction))
                }
                .frame(height: 54)
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { value in
                            let f = min(max(value.location.x / geo.size.width, 0), 1)
                            model.seek(fraction: f)
                        }
                )
            }
            .frame(height: 56)
            .padding(.horizontal, 14)

            HStack {
                Text("音量包络")
                    .font(.system(size: 10))
                    .foregroundStyle(.white.opacity(0.55))
                Spacer()
                Text("拖动节点 · 松手生效")
                    .font(.system(size: 9))
                    .foregroundStyle(.white.opacity(0.3))
            }
            .padding(.horizontal, 14)

            GeometryReader { geo in
                let n = model.envelope.count
                ZStack {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(Color.white.opacity(0.05))

                    Path { p in
                        for i in 0..<n {
                            let x = geo.size.width * CGFloat(i) / CGFloat(n - 1)
                            let y = geo.size.height * (1 - CGFloat(model.envelope[i]))
                            if i == 0 { p.move(to: CGPoint(x: x, y: y)) } else { p.addLine(to: CGPoint(x: x, y: y)) }
                        }
                    }
                    .stroke(Color.orange, lineWidth: 1.6)

                    ForEach(0..<n, id: \.self) { i in
                        let x = geo.size.width * CGFloat(i) / CGFloat(n - 1)
                        let y = geo.size.height * (1 - CGFloat(model.envelope[i]))
                        Circle()
                            .fill(Color.orange)
                            .frame(width: 9, height: 9)
                            .position(x: x, y: y)
                    }
                }
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { value in
                            let count = model.envelope.count
                            let stepX = geo.size.width / CGFloat(count - 1)
                            let idx = min(max(Int((value.location.x / stepX).rounded()), 0), count - 1)
                            let v = Float(min(max(1 - value.location.y / geo.size.height, 0), 1))
                            model.envelope[idx] = v
                        }
                        .onEnded { _ in
                            model.rebuild()
                        }
                )
            }
            .frame(height: 74)
            .padding(.horizontal, 14)

            HStack(spacing: 10) {
                Button("淡入淡出") {
                    model.envelope = [0.1, 0.5, 1, 1, 1, 1, 0.7, 0.3, 0.05]
                    model.rebuild()
                }
                .font(.system(size: 11, weight: .semibold))
                Button("静音") {
                    model.envelope = Array(repeating: 0, count: 9)
                    model.rebuild()
                }
                .font(.system(size: 11, weight: .semibold))
                Spacer()
                Button("恢复") {
                    model.envelope = Array(repeating: 1, count: 9)
                    model.rebuild()
                }
                .font(.system(size: 11, weight: .semibold))
            }
            .buttonStyle(.bordered)
            .tint(.orange)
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
    }
}
