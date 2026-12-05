import SwiftUI

struct NodeGraphView: View {
    @ObservedObject var model: EditorModel

    var body: some View {
        GeometryReader { geo in
            ZStack {
                grid
                connections(size: geo.size)
                ForEach(Array(model.nodes.enumerated()), id: \.element.id) { index, node in
                    nodeChip(node)
                        .position(point(node.pos, geo.size))
                        .gesture(
                            DragGesture(coordinateSpace: .named("graph"))
                                .onChanged { value in
                                    let nx = min(max(value.location.x / geo.size.width, 0.08), 0.92)
                                    let ny = min(max(value.location.y / geo.size.height, 0.12), 0.88)
                                    model.nodes[index].pos = CGPoint(x: nx, y: ny)
                                }
                        )
                }
            }
            .coordinateSpace(name: "graph")
        }
        .frame(maxHeight: .infinity)
        .background(Color(red: 0.07, green: 0.07, blue: 0.09))
    }

    private var grid: some View {
        Canvas { ctx, size in
            let step: CGFloat = 28
            var p = Path()
            var x: CGFloat = 0
            while x < size.width {
                p.move(to: CGPoint(x: x, y: 0))
                p.addLine(to: CGPoint(x: x, y: size.height))
                x += step
            }
            var y: CGFloat = 0
            while y < size.height {
                p.move(to: CGPoint(x: 0, y: y))
                p.addLine(to: CGPoint(x: size.width, y: y))
                y += step
            }
            ctx.stroke(p, with: .color(Color.white.opacity(0.04)), lineWidth: 0.5)
        }
    }

    private func connections(size: CGSize) -> some View {
        Canvas { ctx, canvasSize in
            guard model.nodes.count > 1 else { return }
            for i in 0..<(model.nodes.count - 1) {
                let a = point(model.nodes[i].pos, canvasSize)
                let b = point(model.nodes[i + 1].pos, canvasSize)
                var path = Path()
                path.move(to: a)
                let midX = (a.x + b.x) / 2
                path.addCurve(
                    to: b,
                    control1: CGPoint(x: midX, y: a.y),
                    control2: CGPoint(x: midX, y: b.y)
                )
                ctx.stroke(path, with: .color(model.nodes[i].color.opacity(0.65)), lineWidth: 2)
                ctx.fill(Path(ellipseIn: CGRect(x: a.x - 3, y: a.y - 3, width: 6, height: 6)), with: .color(model.nodes[i].color))
            }
        }
        .allowsHitTesting(false)
    }

    private func nodeChip(_ node: NodeItem) -> some View {
        HStack(spacing: 6) {
            Circle()
                .fill(node.color)
                .frame(width: 8, height: 8)
            Text(node.name)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.white)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color.white.opacity(0.09))
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .stroke(node.color.opacity(0.55), lineWidth: 1)
                )
        )
    }

    private func point(_ p: CGPoint, _ size: CGSize) -> CGPoint {
        CGPoint(x: p.x * size.width, y: p.y * size.height)
    }
}
