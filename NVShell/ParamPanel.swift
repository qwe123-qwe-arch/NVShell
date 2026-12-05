import SwiftUI

struct ParamPanel: View {
    @ObservedObject var model: EditorModel

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                slider("不透明度", value: $model.opacity, range: 0...1, format: "%.2f")
                slider("缩放", value: $model.scale, range: 0.2...2, format: "%.2f")
                slider("旋转", value: $model.rotation, range: -180...180, format: "%.0f°")
                slider("模糊", value: $model.blur, range: 0...20, format: "%.1f")
                Button {
                    model.resetTransforms()
                } label: {
                    Text("重置全部参数")
                        .font(.system(size: 13, weight: .semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(Color.white.opacity(0.08))
                        .foregroundStyle(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
        }
        .frame(maxHeight: .infinity)
    }

    private func slider(_ title: String, value: Binding<Double>, range: ClosedRange<Double>, format: String) -> some View {
        VStack(spacing: 6) {
            HStack {
                Text(title)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.white.opacity(0.7))
                Spacer()
                Text(String(format: format, value.wrappedValue))
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(.purple.opacity(0.9))
            }
            Slider(value: value, in: range)
                .tint(.purple)
        }
    }
}

struct EffectsPanel: View {
    @ObservedObject var model: EditorModel

    private let effects: [(String, String)] = [
        ("高斯模糊", "aqi.medium"),
        ("发光", "sun.max"),
        ("闪烁", "bolt"),
        ("色差", "circle.lefthalf.filled"),
        ("噪点", "square.dashed"),
        ("暗角", "camera.filters")
    ]

    var body: some View {
        ScrollView {
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                ForEach(effects.indices, id: \.self) { i in
                    let item = effects[i]
                    Button {
                        apply(item.0)
                    } label: {
                        VStack(spacing: 8) {
                            Image(systemName: item.1)
                                .font(.system(size: 20))
                                .foregroundStyle(.white.opacity(0.85))
                            Text(item.0)
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(.white.opacity(0.7))
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(Color.white.opacity(0.06))
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)

            Text("特效为界面演示，仅映射到预览的基础参数")
                .font(.system(size: 10))
                .foregroundStyle(.white.opacity(0.3))
        }
        .frame(maxHeight: .infinity)
    }

    private func apply(_ name: String) {
        switch name {
        case "高斯模糊": model.blur = min(model.blur + 4, 20)
        case "发光": model.scale = min(model.scale + 0.1, 2)
        case "闪烁": model.opacity = model.opacity > 0.6 ? 0.5 : 1
        case "色差": model.rotation += 5
        case "噪点": model.opacity = 0.85
        case "暗角": model.scale = max(model.scale - 0.1, 0.2)
        default: break
        }
    }
}
