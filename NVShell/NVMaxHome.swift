import SwiftUI
import PhotosUI

// MARK: - 首页（Compose 风格壳层）
struct NVMaxHomeShell: View {
    @StateObject private var model = EditorModel()
    @State private var inEditor = false
    @State private var showAbout = false
    @State private var showPicker = false
    @State private var pickerItem: PhotosPickerItem?

    var body: some View {
        Group {
            if inEditor {
                NVMaxEditorView(model: model)
                    .overlay(alignment: .topLeading) {
                        Button { inEditor = false } label: {
                            Image(systemName: "chevron.left")
                                .font(.system(size: 15, weight: .bold))
                                .foregroundStyle(.white)
                                .padding(9)
                                .background(Color.black.opacity(0.55))
                                .clipShape(Circle())
                        }
                        .padding(.leading, 10)
                        .padding(.top, 6)
                    }
            } else {
                NVMaxHomeView(
                    inEditor: $inEditor,
                    showAbout: $showAbout,
                    showPicker: $showPicker
                )
            }
        }
        .photosPicker(isPresented: $showPicker, selection: $pickerItem, matching: .videos)
        .onChange(of: pickerItem) { _, item in
            guard let item else { return }
            Task {
                guard let d = try? await item.loadTransferable(type: Data.self) else { return }
                let url = FileManager.default.temporaryDirectory
                    .appendingPathComponent("clip-" + UUID().uuidString + ".mov")
                try? d.write(to: url)
                await MainActor.run {
                    model.setSource(url)
                    inEditor = true
                }
            }
        }
        .sheet(isPresented: $showAbout) {
            NVMaxAboutView()
        }
    }
}

struct NVMaxHomeView: View {
    @Binding var inEditor: Bool
    @Binding var showAbout: Bool
    @Binding var showPicker: Bool

    private let accent = Color(red: 0.24, green: 0.54, blue: 0.98)

    var body: some View {
        ZStack {
            Color.white.ignoresSafeArea()
            VStack(alignment: .leading, spacing: 0) {
                navBar
                startCard
                projectsHeader
                emptyState
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 20)
        }
    }

    private var navBar: some View {
        HStack(spacing: 0) {
            ZStack {
                Circle().fill(Color(white: 0.96))
                Image(systemName: "person.fill")
                    .font(.system(size: 16))
                    .foregroundStyle(Color(white: 0.72))
                Text("z")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(Color(white: 0.55))
                    .offset(x: 11, y: -9)
                Text("z")
                    .font(.system(size: 7, weight: .bold))
                    .foregroundStyle(Color(white: 0.6))
                    .offset(x: 16, y: -14)
            }
            .frame(width: 40, height: 40)

            Spacer()

            Text("NodeVideo MAX")
                .font(.system(size: 21, weight: .bold))
                .foregroundStyle(Color(white: 0.07))

            Spacer()

            Image(systemName: "envelope")
                .font(.system(size: 19, weight: .medium))
                .foregroundStyle(Color(white: 0.08))
                .padding(.trailing, 16)
            Button { showAbout = true } label: {
                Image(systemName: "hexagon")
                    .font(.system(size: 20, weight: .medium))
                    .foregroundStyle(Color(white: 0.08))
            }
        }
        .padding(.top, 6)
        .padding(.bottom, 18)
    }

    private var startCard: some View {
        ZStack(alignment: .leading) {
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(accent)

            HStack {
                Spacer()
                nodeDecor
                    .padding(.trailing, 18)
                    .opacity(0.85)
            }

            VStack(alignment: .leading, spacing: 0) {
                ZStack {
                    Circle().fill(Color.white.opacity(0.18))
                    Image(systemName: "plus")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(.white)
                }
                .frame(width: 52, height: 52)

                Spacer(minLength: 0)

                Text("开始创作")
                    .font(.system(size: 30, weight: .bold))
                    .foregroundStyle(.white)
                Text("请再一次绽放您的才华吧!")
                    .font(.system(size: 14, weight: .regular))
                    .foregroundStyle(.white.opacity(0.72))
                    .padding(.top, 4)
            }
            .padding(.leading, 20)
            .padding(.vertical, 18)
        }
        .frame(height: 196)
        .contentShape(RoundedRectangle(cornerRadius: 24))
        .onTapGesture { showPicker = true }
    }

    private var nodeDecor: some View {
        ZStack {
            VStack(spacing: 0) {
                Spacer()
                HStack(spacing: 8) {
                    ForEach(0..<4, id: \.self) { _ in
                        RoundedRectangle(cornerRadius: 3)
                            .fill(Color.white.opacity(0.22))
                            .frame(width: 26, height: 18)
                    }
                }
                Rectangle()
                    .fill(Color.white.opacity(0.35))
                    .frame(height: 1)
                Spacer()
            }
            .frame(height: 92)

            Rectangle()
                .fill(Color.white.opacity(0.85))
                .frame(width: 1.5, height: 104)
            VStack(spacing: 0) {
                Circle().fill(Color.white).frame(width: 8, height: 8)
                Spacer()
            }
            .frame(height: 104)
            .offset(y: -52)
        }
        .frame(width: 130, height: 120)
    }

    private var projectsHeader: some View {
        HStack {
            Text("我的项目")
                .font(.system(size: 22, weight: .bold))
                .foregroundStyle(Color(white: 0.07))
            Spacer()
            Button { showPicker = true } label: {
                HStack(spacing: 5) {
                    Image(systemName: "square.and.arrow.down")
                        .font(.system(size: 12, weight: .semibold))
                    Text("导入工程")
                        .font(.system(size: 13, weight: .medium))
                }
                .foregroundStyle(Color(white: 0.25))
                .padding(.horizontal, 13)
                .padding(.vertical, 8)
                .background(Color(white: 0.955))
                .clipShape(Capsule())
            }
        }
        .padding(.top, 26)
    }

    private var emptyState: some View {
        VStack(spacing: 10) {
            CurvedArrow()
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

struct CurvedArrow: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        let start = CGPoint(x: rect.midX - 6, y: rect.maxY - 4)
        let end = CGPoint(x: rect.midX + 16, y: rect.minY + 10)
        p.move(to: start)
        p.addCurve(
            to: end,
            control1: CGPoint(x: rect.midX - 46, y: rect.midY + 6),
            control2: CGPoint(x: rect.midX + 6, y: rect.midY - 4)
        )
        p.move(to: CGPoint(x: end.x - 13, y: end.y + 4))
        p.addLine(to: end)
        p.addLine(to: CGPoint(x: end.x - 11, y: end.y + 14))
        return p
    }
}

// MARK: - 关于页（开源组件清单）
struct NVMaxAboutView: View {
    @Environment(\.dismiss) private var dismiss

    private struct Item: Identifiable {
        let id = UUID()
        let name: String
        let version: String
        let desc: String
        let license: String
    }

    private var items: [Item] {
        [
            Item(name: "Kotlin", version: "2.4.10", desc: "项目主要开发语言及 Kotlin 标准运行时。", license: "Apache License 2.0"),
            Item(name: "Jetpack Compose", version: "BOM 2026.06.01", desc: "声明式 UI、图形、运行时与预览支持。", license: "Apache License 2.0"),
            Item(name: "Material 3", version: "BOM 2026.06.01", desc: "Material Design 3 主题与 Compose 组件。", license: "Apache License 2.0"),
            Item(name: "AndroidX Core KTX", version: "1.19.0", desc: "Android 平台 API 的 Kotlin 扩展与兼容能力。", license: "Apache License 2.0"),
            Item(name: "AndroidX Activity Compose", version: "1.13.0", desc: "Activity 生命周期与 Compose 内容集成。", license: "Apache License 2.0"),
            Item(name: "AndroidX Lifecycle", version: "2.11.0", desc: "生命周期感知状态收集、运行时和 ViewModel 支持。", license: "Apache License 2.0"),
            Item(name: "AndroidX Navigation Event", version: "1.1.2", desc: "系统返回、预测性返回和 Compose 导航事件支持。", license: "Apache License 2.0"),
            Item(name: "MIUIX Compose", version: "0.9.3", desc: "MIUIX UI、图标、模糊效果和 Preference 组件。", license: "Apache License 2.0"),
            Item(name: "Cropify", version: "0.5.2", desc: "纯 Compose 图片裁剪组件。", license: "Apache License 2.0"),
            Item(name: "Coil 3", version: "3.5.0", desc: "Compose 网络图片加载、采样和缓存。", license: "Apache License 2.0"),
            Item(name: "MMKV", version: "2.4.1", desc: "腾讯开源的高性能键值存储组件。", license: "BSD 3-Clause License"),
            Item(name: "Jackson Core", version: "2.22.1", desc: "流式 JSON 解析与生成。", license: "Apache License 2.0"),
            Item(name: "OkHttp", version: "5.4.0", desc: "HTTP 请求、连接管理与下载传输。", license: "Apache License 2.0"),
            Item(name: "ZXing Core", version: "3.5.4", desc: "工程二维码图片解析。", license: "Apache License 2.0"),
            Item(name: "Lottie Compose", version: "6.7.1", desc: "Lottie 动画的 Compose 渲染支持。", license: "Apache License 2.0"),
            Item(name: "DKVideoPlayer", version: "3.3.7", desc: "基于系统 MediaPlayer 的轻量视频播放核心。", license: "Apache License 2.0"),
            Item(name: "CoolMallKotlin（青商城）", version: "参考代码", desc: "基于 Kotlin 和 Jetpack Compose 的现代化开源电商学习项目，本项目关于页部分代码参考了其实现。", license: "MIT License")
        ]
    }

    var body: some View {
        ZStack {
            Color(white: 0.965).ignoresSafeArea()
            ScrollView {
                VStack(spacing: 12) {
                    cpuPill
                        .padding(.bottom, 4)
                    ForEach(items) { it in
                        card(it)
                    }
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 14)
            }
        }
        .overlay(alignment: .topLeading) {
            Button { dismiss() } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(Color(white: 0.1))
                    .padding(10)
            }
            .padding(.leading, 6)
        }
    }

    private var cpuPill: some View {
        HStack(spacing: 20) {
            HStack(alignment: .bottom, spacing: 2) {
                ForEach([7, 10, 8, 12, 9], id: \.self) { h in
                    RoundedRectangle(cornerRadius: 1)
                        .fill(Color(red: 0.15, green: 0.48, blue: 0.78))
                        .frame(width: 3, height: CGFloat(h))
                }
            }
            .padding(.trailing, 2)

            stat("CPU", "57%")
            stat("RAM", "1.22 GiB")
            stat("VRAM", "249 MiB")
            stat("FPS", "36")
        }
        .padding(.horizontal, 18)
        .frame(height: 46)
        .background(
            Capsule().fill(Color.white)
        )
        .overlay(Capsule().stroke(Color(white: 0.1), lineWidth: 1.4))
        .frame(maxWidth: .infinity)
    }

    private func stat(_ k: String, _ v: String) -> some View {
        VStack(spacing: 1) {
            Text(k)
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(Color(white: 0.45))
            Text(v)
                .font(.system(size: 15, weight: .bold, design: .rounded))
                .foregroundStyle(Color(white: 0.1))
        }
    }

    private func card(_ it: Item) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top, spacing: 10) {
                Text(it.name)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(Color(white: 0.08))
                Spacer()
                Text(it.version)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Color(red: 0.23, green: 0.47, blue: 0.96))
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(Color(red: 0.92, green: 0.95, blue: 1.0))
                    .clipShape(RoundedRectangle(cornerRadius: 6))
            }
            Text(it.desc)
                .font(.system(size: 13))
                .foregroundStyle(Color(white: 0.4))
                .fixedSize(horizontal: false, vertical: true)
            Text("许可证：" + it.license)
                .font(.system(size: 12))
                .foregroundStyle(Color(white: 0.62))
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color.white)
                .shadow(color: Color.black.opacity(0.04), radius: 6, y: 2)
        )
    }
}
