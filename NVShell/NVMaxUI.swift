import SwiftUI
import PhotosUI
enum NM {
static let bg = Color.black
static let panel = Color(red: 0.110, green: 0.114, blue: 0.129)
static let bar = Color(red: 0.110, green: 0.114, blue: 0.129)
static let blue = Color(red: 0.169, green: 0.427, blue: 0.965)
static let green = Color(red: 0.373, green: 0.769, blue: 0.196)
static let red = Color(red: 0.882, green: 0.231, blue: 0.184)
static let text = Color(white: 0.88)
static let sub = Color(white: 0.58)
static let line = Color(white: 0.14)
}
struct NVMaxRootView: View {
@StateObject private var model = EditorModel()
@State private var showLegacy = false
var body: some View {
NVMaxEditorView(model: model)
.overlay(alignment: .bottomTrailing) {
Button { showLegacy = true } label: {
Image(systemName: "square.grid.2x2")
.font(.system(size: 13, weight: .bold))
.foregroundStyle(.white)
.frame(width: 40, height: 40)
.background(Circle().fill(Color.white.opacity(0.14)))
}
.padding(.trailing, 14)
.padding(.bottom, 56)
}
.fullScreenCover(isPresented: $showLegacy) { ContentView() }
}
}
struct NVMaxEditorView: View {
@ObservedObject var model: EditorModel
@State private var pickerItem: PhotosPickerItem?
@State private var selectedLayer = 1
@State private var showPicker = false
private let layers = ["Root", "Video", "Video", "图像", "文字"]
var body: some View {
ZStack(alignment: .top) {
NM.bg.ignoresSafeArea()
VStack(spacing: 0) {
preview
toolbar
layerStrip
inspector
Spacer(minLength: 0)
timeCodeBar
scheduleBar
transport
}
}
.preferredColorScheme(.dark)
.photosPicker(isPresented: $showPicker, selection: $pickerItem, matching: .videos)
.onChange(of: pickerItem) { _, item in
guard let item else { return }
Task { await load(item) }
}
}
private var preview: some View {
ZStack {
Color.black
if let player = model.player {
PlayerView(player: player)
.opacity(model.opacity)
.scaleEffect(model.scale)
.rotationEffect(.degrees(model.rotation))
.blur(radius: model.blur)
} else {
VStack(spacing: 6) {
Image(systemName: "film.stack")
.font(.system(size: 26))
.foregroundStyle(.white.opacity(0.20))
Text("从相册导入一段视频")
.font(.system(size: 12))
.foregroundStyle(NM.sub)
}
}
cropBox
}
.frame(maxWidth: .infinity)
.frame(height: 219)
.clipped()
}
private var cropBox: some View {
GeometryReader { g in
let inset: CGFloat = 1
ZStack {
Rectangle()
.stroke(Color.white.opacity(0.55), style: StrokeStyle(lineWidth: 0.8, dash: [5, 5]))
corner.position(x: 0, y: 0)
corner.position(x: g.size.width, y: 0)
corner.position(x: 0, y: g.size.height)
corner.position(x: g.size.width, y: g.size.height)
}
.padding(inset)
}
.padding(.horizontal, 36)
.padding(.vertical, 10)
}
private var corner: some View {
ZStack {
Rectangle().fill(NM.blue).frame(width: 9, height: 1.6)
Rectangle().fill(NM.blue).frame(width: 1.6, height: 9)
}
.frame(width: 16, height: 16)
}
private var toolbar: some View {
HStack(spacing: 7) {
tIcon("eye")
tIcon("lock.fill")
tChip("Root", width: 44)
tChip("Video", on: true, width: 50)
tChip("Video", on: true, width: 50)
tIcon("plus", tint: NM.red)
Rectangle().fill(NM.line).frame(width: 1, height: 24)
tIcon("arrow.uturn.backward")
tIcon("arrow.uturn.forward")
Spacer(minLength: 0)
}
.padding(.horizontal, 8)
.frame(height: 42)
.background(NM.bar)
}
private func tIcon(_ n: String, on: Bool = false, tint: Color = .white) -> some View {
Image(systemName: n)
.font(.system(size: 13, weight: .semibold))
.foregroundStyle(on ? .white : tint.opacity(0.85))
.frame(width: 30, height: 29)
.background(on ? NM.blue : Color.white.opacity(0.055))
.clipShape(RoundedRectangle(cornerRadius: 5))
}
private func tChip(_ s: String, on: Bool = false, width: CGFloat = 46) -> some View {
Text(s)
.font(.system(size: 11, weight: .semibold))
.foregroundStyle(on ? .white : NM.sub)
.frame(width: width, height: 29)
.background(on ? NM.blue : Color.white.opacity(0.07))
.clipShape(RoundedRectangle(cornerRadius: 5))
}
private var layerStrip: some View {
ScrollView(.horizontal, showsIndicators: false) {
HStack(spacing: 8) {
ForEach(Array(layers.enumerated()), id: \.offset) { i, name in
VStack(spacing: 3) {
ZStack {
RoundedRectangle(cornerRadius: 6).fill(Color.white.opacity(0.07))
if i == 0 {
Text("Root")
.font(.system(size: 11, weight: .bold))
.foregroundStyle(.white)
} else {
Image(systemName: i < 3 ? "video.fill" : (i == 3 ? "photo.fill" : "textformat"))
.font(.system(size: 15))
.foregroundStyle(.white.opacity(0.75))
}
}
.frame(width: 46, height: 40)
.overlay(
RoundedRectangle(cornerRadius: 6)
.stroke(selectedLayer == i ? NM.red : Color.white.opacity(0.10),
lineWidth: selectedLayer == i ? 1.6 : 0.6)
)
Text(name)
.font(.system(size: 10, weight: .medium))
.foregroundStyle(NM.green)
}
.onTapGesture { selectedLayer = i }
}
Button { showPicker = true } label: {
Image(systemName: "plus")
.font(.system(size: 18, weight: .bold))
.foregroundStyle(.white)
.frame(width: 46, height: 40)
.background(NM.red)
.clipShape(RoundedRectangle(cornerRadius: 6))
}
}
.padding(.horizontal, 10)
.padding(.vertical, 8)
}
.frame(height: 64)
.background(Color.black)
}
private var inspector: some View {
VStack(spacing: 0) {
HStack(spacing: 8) {
Image(systemName: "square.stack.3d.up.fill")
.font(.system(size: 13))
.foregroundStyle(NM.blue)
Text("Video")
.font(.system(size: 13, weight: .semibold))
.foregroundStyle(NM.text)
Spacer()
Text("Transform")
.font(.system(size: 13))
.foregroundStyle(NM.sub)
}
.padding(.horizontal, 14)
.frame(height: 23)
.background(NM.bar)
row("scope", "Center", "0.00", "0.00")
row("clock", "Start Point", "0.00", "1.00")
row("clock", "End Point", "1.00", "0.00")
row("circle.dashed", "Edge Blend", "0.1", "")
row("arrow.left.arrow.right", "Invert", "Off", "")
vmSlider("不透明度", $model.opacity, 0...1)
vmSlider("缩放", $model.scale, 0.2...4)
vmSlider("旋转", $model.rotation, -180...180)
vmSlider("模糊", $model.blur, 0...30)
}
.background(NM.panel)
}
private func row(_ icon: String, _ name: String, _ v1: String, _ v2: String) -> some View {
HStack(spacing: 10) {
Image(systemName: icon)
.font(.system(size: 12))
.foregroundStyle(NM.sub)
.frame(width: 18)
Text(name)
.font(.system(size: 13))
.foregroundStyle(NM.text)
Spacer(minLength: 4)
Text(v1)
.font(.system(size: 13, design: .monospaced))
.foregroundStyle(NM.blue)
if !v2.isEmpty {
Text(v2)
.font(.system(size: 13, design: .monospaced))
.foregroundStyle(NM.blue)
}
}
.padding(.horizontal, 14)
.frame(height: 27)
.overlay(alignment: .bottom) {
Rectangle().fill(NM.line).frame(height: 0.5)
}
}
private func vmSlider(_ t: String, _ v: Binding<Double>, _ r: ClosedRange<Double> = 0...1) -> some View {
HStack(spacing: 10) {
Text(t)
.font(.system(size: 13))
.foregroundStyle(NM.text)
.frame(width: 58, alignment: .leading)
GeometryReader { g in
let span = r.upperBound - r.lowerBound
let frac = CGFloat(min(max((v.wrappedValue - r.lowerBound) / span, 0), 1))
ZStack(alignment: .leading) {
Capsule().fill(Color(white: 0.30)).frame(height: 4)
Capsule().fill(NM.blue).frame(width: max(g.size.width * frac, 4), height: 4)
Circle()
.fill(Color.white)
.frame(width: 22, height: 22)
.shadow(color: .black.opacity(0.35), radius: 2, y: 1)
.offset(x: min(max(g.size.width * frac - 11, 0), max(g.size.width - 22, 0)))
}
.frame(height: 22)
.contentShape(Rectangle())
.gesture(
DragGesture(minimumDistance: 0).onChanged { val in
let f = min(max(val.location.x / g.size.width, 0), 1)
v.wrappedValue = r.lowerBound + Double(f) * span
}
)
}
.frame(height: 22)
Text(String(format: "%.2f", v.wrappedValue))
.font(.system(size: 13, design: .monospaced))
.foregroundStyle(NM.blue)
.frame(width: 46, alignment: .trailing)
}
.padding(.horizontal, 14)
.frame(height: 28)
}
private var timeCodeBar: some View {
HStack {
Text(fmt(0))
Spacer()
Text(fmt(model.playhead))
Spacer()
Text(fmt(model.totalDuration))
}
.font(.system(size: 11, weight: .bold, design: .monospaced))
.foregroundStyle(NM.green)
.padding(.horizontal, 12)
.frame(height: 22)
.background(Color.black)
}
private var scheduleBar: some View {
GeometryReader { g in
ZStack(alignment: .leading) {
Rectangle().fill(NM.green)
if model.clips.isEmpty {
Rectangle().fill(Color.black.opacity(0.22)).frame(height: 4).offset(y: 2)
} else {
ForEach(Array(model.clips.enumerated()), id: \.element.id) { i, clip in
let total = max(model.totalDuration, 0.1)
let x = g.size.width * CGFloat(model.clipStarts[safe: i] ?? 0) / CGFloat(total)
let w = g.size.width * CGFloat(clip.duration / total)
Rectangle()
.fill(clip.id == model.selectedClipID ? Color.black.opacity(0.28) : Color.black.opacity(0.14))
.frame(width: max(w - 1.5, 2), height: 15)
.offset(x: x)
}
}
Rectangle()
.fill(Color.white)
.frame(width: 2, height: 15)
.offset(x: g.size.width * CGFloat(model.playheadFraction))
}
.contentShape(Rectangle())
.gesture(
DragGesture(minimumDistance: 0).onChanged { v in
let f = min(max(v.location.x / g.size.width, 0), 1)
model.seek(fraction: f)
}
)
}
.frame(height: 15)
}
private var transport: some View {
HStack(spacing: 0) {
tr("house.fill", 22)
tr("text.bubble.fill", 21)
tr("backward.end.fill", 22)
Button { model.togglePlay() } label: {
Image(systemName: model.isPlaying ? "pause.fill" : "play.fill")
.font(.system(size: 26, weight: .bold))
.foregroundStyle(.white)
.frame(maxWidth: .infinity, minHeight: 44)
}
tr("forward.end.fill", 22)
tr("gearshape.fill", 22)
tr("questionmark", 22)
}
.frame(maxWidth: .infinity)
.frame(height: 60)
.background(Color(red: 0.09, green: 0.09, blue: 0.10))
.overlay(alignment: .top) {
Rectangle().fill(Color.black).frame(height: 0.5)
}
.padding(.bottom, 6)
}
private func tr(_ n: String, _ s: CGFloat) -> some View {
Image(systemName: n)
.font(.system(size: s, weight: .medium))
.foregroundStyle(NM.text)
.frame(maxWidth: .infinity, minHeight: 44)
}
private func fmt(_ x: Double) -> String {
let t = Int(x.rounded())
return String(format: "%02d:%02d:%02d", t / 3600, (t / 60) % 60, t % 60)
}
private func load(_ item: PhotosPickerItem) async {
guard let d = try? await item.loadTransferable(type: Data.self) else { return }
let url = FileManager.default.temporaryDirectory
.appendingPathComponent("clip-" + UUID().uuidString + ".mov")
try? d.write(to: url)
await MainActor.run { model.setSource(url) }
}
}