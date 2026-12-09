import SwiftUI

@objc class NVOverlayFactory: NSObject {
    @objc static func makeViewController() -> UIViewController {
        let vc = UIHostingController(rootView: NVOverlayHome())
        vc.overrideUserInterfaceStyle = .light
        vc.view.backgroundColor = .white
        return vc
    }
}

struct NVOverlayHome: View {
    private let accent = Color(red: 0.24, green: 0.54, blue: 0.98)
    @State private var showWorld = false
    @State private var showLogin = false
    @State private var msg: String?

    var body: some View {
        ZStack {
            Color.white.ignoresSafeArea()
            VStack(alignment: .leading, spacing: 0) {
                navBar
                startCard
                projectsHeader
                emptyState
                Spacer(minLength: 0)
                NVOverlayVersion()
            }
            .padding(.horizontal, 20)
        }
        .fullScreenCover(isPresented: $showWorld) { NVMaxWorldView() }
        .sheet(isPresented: $showLogin) {
            NVMaxLoginSheet(onGoWorld: {
                showLogin = false
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { NVOverlayEnterEditor() }
            })
        }
        .alert("提示", isPresented: Binding(get: { msg != nil }, set: { if !$0 { msg = nil } })) {
            Button("好") { msg = nil }
        } message: { Text(msg ?? "") }
    }

    private var navBar: some View {
        HStack(spacing: 0) {
            Button { NVHaptic.tap(); showLogin = true } label: {
                ZStack {
                    Circle().fill(Color(white: 0.96))
                    Image(systemName: "person.fill")
                        .font(.system(size: 16))
                        .foregroundStyle(Color(white: 0.72))
                    Text("z").font(.system(size: 9, weight: .bold))
                        .foregroundStyle(Color(white: 0.55)).offset(x: 11, y: -9)
                    Text("z").font(.system(size: 7, weight: .bold))
                        .foregroundStyle(Color(white: 0.6)).offset(x: 16, y: -14)
                }
                .frame(width: 40, height: 40)
            }
            .buttonStyle(NVPressStyle(scale: 0.88))

            Spacer()
            Text("NodeVideo MAX")
                .font(.system(size: 21, weight: .bold))
                .foregroundStyle(Color(white: 0.07))
            Spacer()
            Button { NVHaptic.tap(); msg = "反馈通道：可在 QQ 群提交" } label: {
                Image(systemName: "envelope")
                    .font(.system(size: 19, weight: .medium))
                    .foregroundStyle(Color(white: 0.08))
                    .padding(.trailing, 16)
            }
            .buttonStyle(NVPressStyle(scale: 0.86))
            Button { NVHaptic.tap(); showWorld = true } label: {
                Image(systemName: "hexagon")
                    .font(.system(size: 20, weight: .medium))
                    .foregroundStyle(Color(white: 0.08))
            }
            .buttonStyle(NVPressStyle(scale: 0.86))
        }
        .padding(.top, 6)
        .padding(.bottom, 18)
    }

    private var startCard: some View {
        Button {
            NVHaptic.tap()
            NVOverlayEnterEditor()
        } label: {
            ZStack(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: 24, style: .continuous).fill(accent)

                GeometryReader { geo in
                    let w = geo.size.width
                    ZStack(alignment: .topLeading) {
                        HStack(spacing: 8.2) {
                        ForEach(0..<4, id: \.self) { _ in
                            RoundedRectangle(cornerRadius: 4.5, style: .continuous)
                                .fill(Color.white.opacity(0.24))
                                .frame(width: 26, height: 17.8)
                        }
                    }
                    .offset(x: w - 147.2, y: 89.6)

                    Rectangle().fill(Color.white.opacity(0.42))
                        .frame(width: 129.7, height: 1)
                        .offset(x: w - 148, y: 107.9)

                    Rectangle().fill(Color.white.opacity(0.92))
                        .frame(width: 1.3, height: 103.7)
                        .offset(x: w - 84, y: 45.7)

                    Circle().fill(Color(red: 0.18, green: 0.42, blue: 0.878))
                        .frame(width: 10, height: 10)
                        .offset(x: w - 88.3, y: -5)
                    }
                }

                VStack(alignment: .leading, spacing: 0) {
                    ZStack {
                        Circle().fill(Color.white.opacity(0.20))
                        Rectangle().fill(Color.white.opacity(0.96)).frame(width: 20, height: 1.8)
                        Rectangle().fill(Color.white.opacity(0.96)).frame(width: 1.8, height: 20)
                    }
                    .frame(width: 52, height: 52)

                    Spacer(minLength: 0)

                    Text("开始创作")
                        .font(.system(size: 30, weight: .bold))
                        .foregroundStyle(.white)
                    Text("请再一次绽放您的才华吧!")
                        .font(.system(size: 14))
                        .foregroundStyle(.white.opacity(0.74))
                        .padding(.top, 9)
                }
                .padding(.leading, 20)
                .padding(.top, 18)
                .padding(.bottom, 18)
            }
            .frame(height: 195)
            .contentShape(RoundedRectangle(cornerRadius: 24))
        }
        .buttonStyle(NVPressStyle(scale: 0.975))
    }

    private var projectsHeader: some View {
        HStack {
            Text("我的项目")
                .font(.system(size: 22, weight: .bold))
                .foregroundStyle(Color(white: 0.07))
            Spacer()
            Button { NVHaptic.tap(); NVOverlayEnterImport() } label: {
                HStack(spacing: 5) {
                    Image(systemName: "square.and.arrow.down")
                        .font(.system(size: 12, weight: .semibold))
                    Text("导入工程").font(.system(size: 13, weight: .medium))
                }
                .foregroundStyle(Color(white: 0.25))
                .padding(.horizontal, 13)
                .padding(.vertical, 8)
                .background(Color(white: 0.955))
                .clipShape(Capsule())
            }
            .buttonStyle(NVPressStyle(scale: 0.9))
        }
        .padding(.top, 26)
    }

    private var emptyState: some View {
        VStack(spacing: 10) {
            NVOverlayArrow()
                .stroke(accent.opacity(0.9), lineWidth: 3)
                .frame(width: 90, height: 86)
                .padding(.top, 26)
            Text("还没有工程")
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(Color(white: 0.08))
            Text("点击上方卡片，开始你的第一次创作")
                .font(.system(size: 14))
                .foregroundStyle(Color(white: 0.55))
        }
        .frame(maxWidth: .infinity)
    }
}

struct NVOverlayVersion: View {
    var body: some View {
        HStack(spacing: 4) {
            Text("NV MAX").font(.system(size: 10, weight: .semibold))
            Text("v38 · 内核").font(.system(size: 10))
        }
        .foregroundStyle(Color(white: 0.72))
        .frame(maxWidth: .infinity)
        .padding(.bottom, 10)
    }
}

struct NVOverlayArrow: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        let start = CGPoint(x: rect.midX - 6, y: rect.maxY - 4)
        let end = CGPoint(x: rect.midX + 16, y: rect.minY + 10)
        p.move(to: start)
        p.addCurve(to: end,
                   control1: CGPoint(x: rect.midX - 46, y: rect.midY + 6),
                   control2: CGPoint(x: rect.midX + 6, y: rect.midY - 4))
        p.move(to: CGPoint(x: end.x - 13, y: end.y + 4))
        p.addLine(to: end)
        p.addLine(to: CGPoint(x: end.x - 11, y: end.y + 14))
        return p
    }
}
