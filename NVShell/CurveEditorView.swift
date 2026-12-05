import SwiftUI

struct CurveEditorView: View {
    @ObservedObject var model: EditorModel

    var body: some View {
        VStack(spacing: 8) {
            Picker("", selection: $model.curveChannel) {
                Text("不透明度").tag(0)
                Text("缩放").tag(1)
                Text("旋转").tag(2)
                Text("模糊").tag(3)
            }
            .pickerStyle(.segmented)
            .padding(.horizontal, 14)

            GeometryReader { geo in
                ZStack {
                    grid
                    curveLayer(size: geo.size)
                    playhead(size: geo.size)
                    ForEach(model.keyframes) { key in
                        Circle()
                            .fill(Color.orange)
                            .frame(width: 11, height: 11)
                            .position(point(key, geo.size))
                            .gesture(
                                DragGesture(coordinateSpace: .named("curve"))
                                    .onChanged { value in
                                        guard let idx = model.keyframes.firstIndex(where: { $0.id == key.id }) else { return }
                                        let maxT = max(model.duration, 1)
                                        let t = min(max(value.location.x / geo.size.width, 0), 1) * maxT
                                        let v = 1 - min(max(value.location.y / geo.size.height, 0), 1)
                                        model.keyframes[idx].t = t
                                        model.keyframes[idx].v = min(max(v, 0), 1)
                                        model.keyframes.sort { $0.t < $1.t }
                                        model.applyCurve(at: model.playhead)
                                    }
                            )
                    }
                }
                .coordinateSpace(name: "curve")
            }
            .frame(height: 190)
            .padding(.horizontal, 14)

            HStack(spacing: 10) {
                Button {
                    model.addKeyframeAtPlayhead()
                } label: {
                    Label("在播放头加关键帧", systemImage: "plus.circle")
                        .font(.system(size: 12, weight: .semibold))
                }
                Button {
                    model.keyframes = []
                } label: {
                    Label("清空曲线", systemImage: "trash")
                        .font(.system(size: 12, weight: .semibold))
                }
                Spacer()
                Text("\(model.keyframes.count) 个关键帧")
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.4))
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 12)
        }
        .padding(.top, 10)
        .frame(maxHeight: .infinity, alignment: .top)
    }

    private var grid: some View {
        Canvas { ctx, size in
            var p = Path()
            for i in 0...4 {
                let y = size.height * CGFloat(i) / 4
                p.move(to: CGPoint(x: 0, y: y))
                p.addLine(to: CGPoint(x: size.width, y: y))
            }
            for i in 0...8 {
                let x = size.width * CGFloat(i) / 8
                p.move(to: CGPoint(x: x, y: 0))
                p.addLine(to: CGPoint(x: x, y: size.height))
            }
            ctx.stroke(p, with: .color(Color.white.opacity(0.06)), lineWidth: 0.5)
        }
    }

    private func curveLayer(size: CGSize) -> some View {
        Canvas { ctx, canvasSize in
            guard model.keyframes.count >= 2 else { return }
            let sorted = model.keyframes.sorted { $0.t < $1.t }
            let maxT = max(model.duration, 1)
            var path = Path()
            let steps = 120
            for i in 0...steps {
                let t = maxT * Double(i) / Double(steps)
                let v = model.normalizedValue(at: t)
                let px = canvasSize.width * CGFloat(t / maxT)
                let py = canvasSize.height * CGFloat(1 - v)
                if i == 0 {
                    path.move(to: CGPoint(x: px, y: py))
                } else {
                    path.addLine(to: CGPoint(x: px, y: py))
                }
            }
            ctx.stroke(path, with: .color(Color.orange.opacity(0.9)), lineWidth: 2)

            for k in sorted {
                let px = canvasSize.width * CGFloat(k.t / maxT)
                let py = canvasSize.height * CGFloat(1 - k.v)
                ctx.fill(Path(ellipseIn: CGRect(x: px - 1.5, y: py - 1.5, width: 3, height: 3)), with: .color(.white))
            }
        }
        .allowsHitTesting(false)
    }

    private func playhead(size: CGSize) -> some View {
        Rectangle()
            .fill(Color.red.opacity(0.8))
            .frame(width: 1.5, height: size.height)
            .position(x: size.width * CGFloat(model.playheadFraction), y: size.height / 2)
            .allowsHitTesting(false)
    }

    private func point(_ key: Keyframe, _ size: CGSize) -> CGPoint {
        let maxT = max(model.duration, 1)
        return CGPoint(
            x: size.width * CGFloat(key.t / maxT),
            y: size.height * CGFloat(1 - key.v)
        )
    }
}
