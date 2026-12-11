import SwiftUI
import PhotosUI

// 首页：按录屏里的白底 NV MAX 逐像素复刻（Pencil 手绘感五边形 + 蓝卡）
struct NVMaxWhiteShell: View {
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
NVMaxWhiteHome(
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

struct NVMaxWhiteHome: View {
@Binding var inEditor: Bool
@Binding var showAbout: Bool
@Binding var showPicker: Bool
@Binding var showImport: Bool
@Binding var showLoginCard: Bool

private let accent = Color(red: 0.231, green: 0.478, blue: 0.965)
private let pencilYellow = Color(red: 1.0, green: 0.886, blue: 0.478)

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
Circle().fill(Color(white: 0.955))
Image(systemName: "person.fill")
.font(.system(size: 14))
.foregroundStyle(Color(white: 0.74))
Text("z")
.font(.system(size: 8, weight: .bold))
.foregroundStyle(Color(white: 0.55))
.offset(x: 10, y: -8)
Text("z")
.font(.system(size: 6, weight: .bold))
.foregroundStyle(Color(white: 0.6))
.offset(x: 14, y: -12)
}
.frame(width: 32, height: 32)

Spacer()

Text("NodeVideo MAX")
.font(.system(size: 22, weight: .black))
.foregroundStyle(Color(white: 0.05))

Spacer()

Image(systemName: "envelope")
.font(.system(size: 18, weight: .medium))
.foregroundStyle(Color(white: 0.07))
.padding(.trailing, 15)
.nvPress(0.88)

Button { showAbout = true } label: {
Image(systemName: "hexagon")
.font(.system(size: 19, weight: .medium))
.foregroundStyle(Color(white: 0.07))
.nvPress(0.88)
}
}
.padding(.top, 4)
.padding(.bottom, 16)
}

private var startCard: some View {
ZStack(alignment: .topLeading) {
RoundedRectangle(cornerRadius: 16, style: .continuous)
.fill(accent)

GeometryReader { geo in
let w = geo.size.width
let h = geo.size.height
ZStack(alignment: .topLeading) {
HStack(spacing: 8) {
ForEach(0..<4, id: \.self) { _ in
RoundedRectangle(cornerRadius: 4, style: .continuous)
.fill(Color.white.opacity(0.22))
.frame(width: 25, height: 17)
}
}
.offset(x: w - 148, y: h * 0.50)

Rectangle()
.fill(Color.white.opacity(0.40))
.frame(width: 130, height: 1)
.offset(x: w - 148, y: h * 0.61)

Rectangle()
.fill(Color.white.opacity(0.9))
.frame(width: 1.2, height: h * 0.58)
.offset(x: w - 86, y: h * 0.20)
}
}

VStack(alignment: .leading, spacing: 0) {
ZStack {
Circle().fill(Color.white.opacity(0.18))
Rectangle().fill(Color.white.opacity(0.96))
.frame(width: 18, height: 1.6)
Rectangle().fill(Color.white.opacity(0.96))
.frame(width: 1.6, height: 18)
}
.frame(width: 37, height: 37)

Spacer(minLength: 0)

Text("开始创作")
.font(.system(size: 30, weight: .bold))
.foregroundStyle(.white)
Text("请再一次绽放您的才华吧!")
.font(.system(size: 14, weight: .regular))
.foregroundStyle(.white.opacity(0.80))
.padding(.top, 10)
}
.padding(.leading, 22)
.padding(.top, 16)
.padding(.bottom, 16)
}
.frame(height: 162)
.contentShape(RoundedRectangle(cornerRadius: 16))
.nvPress(0.97)
.onTapGesture { inEditor = true }
}

private var projectsHeader: some View {
HStack {
Text("我的项目")
.font(.system(size: 22, weight: .black))
.foregroundStyle(Color(white: 0.05))
Spacer()
Button { showImport = true } label: {
HStack(spacing: 5) {
Image(systemName: "square.and.arrow.down")
.font(.system(size: 12, weight: .semibold))
Text("导入工程")
.font(.system(size: 13, weight: .medium))
}
.foregroundStyle(Color(white: 0.22))
.padding(.horizontal, 14)
.padding(.vertical, 8)
.background(Color(white: 0.955))
.clipShape(Capsule())
.nvPress(0.92)
}
}
.padding(.top, 22)
}

private var emptyState: some View {
ZStack(alignment: .top) {
VStack(spacing: 0) {
ZStack {
WobblyPentagon()
.stroke(pencilYellow,
style: StrokeStyle(lineWidth: 9, lineCap: .round, lineJoin: .round))
PentagonDots()
CurvedArrow()
.stroke(accent, style: StrokeStyle(lineWidth: 3.2, lineCap: .round, lineJoin: .round))
.frame(width: 58, height: 74)
.offset(x: -6, y: -26)
Text("还没有工程")
.font(.system(size: 18, weight: .bold))
.foregroundStyle(Color(white: 0.07))
.offset(y: 40)
}
.frame(width: 197, height: 160)
Text("点击上方卡片，开始你的第一次创作")
.font(.system(size: 14))
.foregroundStyle(Color(white: 0.55))
.padding(.top, 2)
}
.frame(maxWidth: .infinity)

Button { showLoginCard = true } label: {
NVMaxHead(size: 66).nvPress(0.9)
}
.buttonStyle(.plain)
.frame(maxWidth: .infinity, alignment: .leading)
.offset(x: 8, y: 54)
}
.padding(.top, 2)
.offset(y: -8)
}
}

// 手绘感黄色五边形
struct WobblyPentagon: Shape {
static let unitPoints: [CGPoint] = [
CGPoint(x: 0.50, y: 0.015),
CGPoint(x: 0.965, y: 0.43),
CGPoint(x: 0.79, y: 0.965),
CGPoint(x: 0.31, y: 1.0),
CGPoint(x: 0.025, y: 0.45)
]
func path(in rect: CGRect) -> Path {
var p = Path()
let ps = WobblyPentagon.unitPoints.map {
CGPoint(x: rect.minX + $0.x * rect.width, y: rect.minY + $0.y * rect.height)
}
p.move(to: ps[0])
for i in 1..<ps.count { p.addLine(to: ps[i]) }
p.closeSubpath()
return p
}
}

struct PentagonDots: View {
var body: some View {
GeometryReader { g in
ForEach(0..<5, id: \.self) { i in
Circle()
.fill(Color(red: 1.0, green: 0.886, blue: 0.478))
.frame(width: 12, height: 12)
.position(x: WobblyPentagon.unitPoints[i].x * g.size.width,
y: WobblyPentagon.unitPoints[i].y * g.size.height)
}
}
}
}

struct NVTri: Shape {
func path(in rect: CGRect) -> Path {
var p = Path()
p.move(to: CGPoint(x: rect.midX, y: rect.minY))
p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
p.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
p.closeSubpath()
return p
}
}

struct NVHairCap: Shape {
func path(in rect: CGRect) -> Path {
var p = Path()
p.move(to: CGPoint(x: rect.minX, y: rect.maxY))
p.addQuadCurve(to: CGPoint(x: rect.maxX, y: rect.maxY),
control: CGPoint(x: rect.midX, y: rect.minY - rect.height * 0.55))
let n = 7
for i in 0..<n {
let nx = rect.maxX - rect.width / CGFloat(n) * CGFloat(i + 1)
let ny = rect.maxY - (i % 2 == 0 ? rect.height * 0.24 : 0)
p.addLine(to: CGPoint(x: nx, y: ny))
}
p.closeSubpath()
return p
}
}

// 空状态左下角小头像
struct NVMaxHead: View {
var size: CGFloat
private var hairBlue: Color { Color(red: 0.36, green: 0.63, blue: 0.97) }
private var eyeBlue: Color { Color(red: 0.09, green: 0.32, blue: 0.68) }
var body: some View {
ZStack {
Circle().fill(Color(red: 0.82, green: 0.92, blue: 1.0))
NVHairCap()
.fill(hairBlue)
.frame(width: size * 0.98, height: size * 0.55)
.offset(y: -size * 0.12)
HStack(spacing: size * 0.17) {
Circle().fill(eyeBlue).frame(width: size * 0.085, height: size * 0.115)
Circle().fill(eyeBlue).frame(width: size * 0.085, height: size * 0.115)
}
.offset(y: size * 0.05)
HStack(spacing: size * 0.36) {
Capsule().fill(Color(red: 1.0, green: 0.68, blue: 0.72).opacity(0.8))
.frame(width: size * 0.11, height: size * 0.06)
Capsule().fill(Color(red: 1.0, green: 0.68, blue: 0.72).opacity(0.8))
.frame(width: size * 0.11, height: size * 0.06)
}
.offset(y: size * 0.17)
NVTri()
.fill(Color(red: 0.22, green: 0.50, blue: 0.92))
.frame(width: size * 0.26, height: size * 0.26)
.offset(y: -size * 0.46)
}
.frame(width: size, height: size)
}
}

@objc class NVWhiteHomeFactory: NSObject {
@objc static func makeViewController() -> UIViewController {
let vc = UIHostingController(rootView: NVMaxWhiteShell())
vc.overrideUserInterfaceStyle = .light
vc.view.backgroundColor = .white
return vc
}
}
