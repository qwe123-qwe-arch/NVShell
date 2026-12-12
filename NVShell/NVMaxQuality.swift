import SwiftUI
import Foundation

struct NVMaxQuality: View {
    @Binding var shown: Bool
    @State private var res: Int
    @State private var fps: Int
    @State private var note: String?

    private let resOptions: [(String, Int)] = [
        ("2K · 1440P", 1440),
        ("4K · 2160P", 2160),
        ("8K · 4320P", 4320)
    ]
    private let fpsOptions = [90, 120, 144, 240]

    init(shown: Binding<Bool>) {
        _shown = shown
        let r = UserDefaults.standard.integer(forKey: "resolution")
        let f = UserDefaults.standard.integer(forKey: "framerate")
        _res = State(initialValue: r > 0 ? r : 1080)
        _fps = State(initialValue: f > 0 ? f : 30)
    }

    var body: some View {
        ZStack {
            nvMaxPage.ignoresSafeArea()
            VStack(spacing: 0) {
                header
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        section("分辨率")
                        ForEach(resOptions, id: \.1) { opt in
                            row(opt.0, active: res == opt.1) {
                                res = opt.1
                                apply()
                            }
                        }
                        section("帧率")
                        ForEach(fpsOptions, id: \.self) { f in
                            row("\(f) fps", active: fps == f) {
                                fps = f
                                apply()
                            }
                        }
                        VStack(alignment: .leading, spacing: 6) {
                            Text("当前 \(res)P · \(fps) fps")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(nvMaxInk)
                            Text("写入 resolution / framerate 两个键。若内核导出面板不读它们，在导出面板里手动填数字即可。")
                                .font(.system(size: 12))
                                .foregroundStyle(nvMaxGray)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(.top, 8)
                        .padding(.bottom, 40)
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                }
                .scrollIndicators(.hidden)
            }
        }
        .overlay(alignment: .top) {
            if let note {
                Text(note)
                    .font(.system(size: 13))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 9)
                    .background(Capsule().fill(Color.black.opacity(0.78)))
                    .padding(.top, 54)
                    .transition(.opacity)
            }
        }
    }

    private var header: some View {
        HStack {
            Button { shown = false } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 19, weight: .semibold))
                    .foregroundStyle(nvMaxInk)
                    .frame(width: 40, height: 40, alignment: .leading)
            }
            .buttonStyle(.plain)
            Spacer()
            Text("导出画质")
                .font(.system(size: 19, weight: .semibold))
                .foregroundStyle(nvMaxInk)
            Spacer()
            Color.clear.frame(width: 40, height: 40)
        }
        .padding(.horizontal, 16)
        .padding(.top, 6)
    }

    private func section(_ t: String) -> some View {
        Text(t)
            .font(.system(size: 13, weight: .medium))
            .foregroundStyle(nvMaxGray)
            .padding(.top, 6)
    }

    private func row(_ title: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                Text(title)
                    .font(.system(size: 17, weight: active ? .semibold : .regular))
                    .foregroundStyle(active ? nvMaxBlue : nvMaxInk)
                Spacer()
                if active {
                    Image(systemName: "checkmark")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(nvMaxBlue)
                }
            }
            .padding(.horizontal, 16)
            .frame(height: 56)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.white))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func apply() {
        UserDefaults.standard.set(res, forKey: "resolution")
        UserDefaults.standard.set(fps, forKey: "framerate")
        UserDefaults.standard.synchronize()
        note = "已写入 \(res)P / \(fps)fps"
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) {
            note = nil
        }
    }
}
