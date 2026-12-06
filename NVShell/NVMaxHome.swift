import SwiftUI
import PhotosUI
struct NVMaxHomeShell: View {
@StateObject private var model = EditorModel()
@State private var inEditor = false
@State private var showAbout = false
@State private var showPicker = false
@State private var pickerItem: PhotosPickerItem?
@State private var showImport = false
@State private var showLoginCard = false
@State private var goWorld = false
@State private var showWorld = false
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
showPicker: $showPicker,
showImport: $showImport,
showLoginCard: $showLoginCard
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
.sheet(isPresented: $showImport) {
NVMaxImportSheet { url in
model.setSource(url)
inEditor = true
}
}
.sheet(isPresented: $showLoginCard, onDismiss: {
if goWorld {
goWorld = false
showWorld = true
}
}) {
NVMaxLoginSheet(onGoWorld: { goWorld = true; showLoginCard = false })
}
.fullScreenCover(isPresented: $showWorld) {
NVMaxWorldView()
}
.fullScreenCover(isPresented: $showAbout) {
NVMaxAboutUsView()
}
}
}
struct NVMaxHomeView: View {
@Binding var inEditor: Bool
@Binding var showAbout: Bool
@Binding var showPicker: Bool
@Binding var showImport: Bool
@Binding var showLoginCard: Bool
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
ZStack(alignment: .topLeading) {
RoundedRectangle(cornerRadius: 24, style: .continuous)
.fill(accent)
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
Rectangle()
.fill(Color.white.opacity(0.42))
.frame(width: 129.7, height: 1)
.offset(x: w - 148, y: 107.9)
Rectangle()
.fill(Color.white.opacity(0.92))
.frame(width: 1.3, height: 103.7)
.offset(x: w - 84, y: 45.7)
Circle()
.fill(Color(red: 0.18, green: 0.42, blue: 0.878))
.frame(width: 10, height: 10)
.offset(x: w - 88.3, y: -5)
}
}
VStack(alignment: .leading, spacing: 0) {
ZStack {
Circle().fill(Color.white.opacity(0.20))
Rectangle().fill(Color.white.opacity(0.96))
.frame(width: 20, height: 1.8)
Rectangle().fill(Color.white.opacity(0.96))
.frame(width: 1.8, height: 20)
}
.frame(width: 52, height: 52)
Spacer(minLength: 0)
Text("开始创作")
.font(.system(size: 30, weight: .bold))
.foregroundStyle(.white)
Text("请再一次绽放您的才华吧!")
.font(.system(size: 14, weight: .regular))
.foregroundStyle(.white.opacity(0.74))
.padding(.top, 9)
}
.padding(.leading, 20)
.padding(.top, 18)
.padding(.bottom, 18)
}
.frame(height: 195)
.contentShape(RoundedRectangle(cornerRadius: 24))
.onTapGesture { inEditor = true }
}
private var projectsHeader: some View {
HStack {
Text("我的项目")
.font(.system(size: 22, weight: .bold))
.foregroundStyle(Color(white: 0.07))
Spacer()
Button { showImport = true } label: {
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
.overlay(alignment: .leading) {
Button { showLoginCard = true } label: {
NVMaxChibi(kind: .shark, size: 82)
}
.buttonStyle(.plain)
.offset(x: -4, y: 22)
}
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