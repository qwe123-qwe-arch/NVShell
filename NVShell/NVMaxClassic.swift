import SwiftUI
struct NVMaxClassicHome: View {
var onStart: () -> Void
var onImport: () -> Void
var onAbout: () -> Void
var onSwitch: () -> Void = {}
@State private var showContact = false
@State private var toast: String?
private let ink = Color(white: 0.92)
private let dim = Color(white: 0.55)
private let cardFill = Color(white: 0.075)
private let blueDeep = Color(red: 0.09, green: 0.26, blue: 0.45)
private let barBlue = Color(red: 0.11, green: 0.23, blue: 0.38)
var body: some View {
ZStack {
Color(white: 0.035).ignoresSafeArea()
VStack(spacing: 0) {
topBar
actionRow
tabBar
sortBar
ScrollView {
VStack(spacing: 12) {
projectRow
}
.padding(.horizontal, 14)
.padding(.top, 14)
}
.scrollIndicators(.hidden)
}
if showContact {
contactDialog
}
if let toast {
VStack {
Spacer()
Text(toast)
.font(.system(size: 14))
.foregroundStyle(.white)
.padding(.horizontal, 16)
.padding(.vertical, 10)
.background(Capsule().fill(Color.black.opacity(0.82)))
.padding(.bottom, 46)
Spacer().frame(height: 0)
}
}
}
.preferredColorScheme(.dark)
}
private var topBar: some View {
HStack(spacing: 12) {
Text("Node Video")
.font(.system(size: 22, weight: .semibold))
.foregroundStyle(Color(white: 0.62))
Spacer(minLength: 0)
Button { showContact = true } label: {
HStack(spacing: 5) {
Image(systemName: "diamond.fill")
.font(.system(size: 10))
Text("PRO")
.font(.system(size: 13, weight: .heavy))
}
.foregroundStyle(Color(white: 0.08))
.padding(.horizontal, 12)
.frame(height: 24)
.background(
RoundedRectangle(cornerRadius: 5, style: .continuous)
.fill(Color(red: 0.78, green: 0.72, blue: 0.24))
)
}
.buttonStyle(.plain)
Button { onSwitch() } label: {
Image(systemName: "circle.lefthalf.filled")
.font(.system(size: 18, weight: .medium))
.foregroundStyle(Color(white: 0.8))
.frame(width: 30, height: 30)
}
.buttonStyle(.plain)
Button { onAbout() } label: {
Image(systemName: "list.bullet.rectangle")
.font(.system(size: 17, weight: .medium))
.foregroundStyle(Color(white: 0.8))
.frame(width: 30, height: 30)
}
.buttonStyle(.plain)
Button { onAbout() } label: {
Image(systemName: "gearshape")
.font(.system(size: 18, weight: .medium))
.foregroundStyle(Color(white: 0.8))
.frame(width: 30, height: 30)
}
.buttonStyle(.plain)
}
.padding(.horizontal, 14)
.padding(.top, 10)
.padding(.bottom, 22)
}
private var actionRow: some View {
HStack(spacing: 14) {
Button { onStart() } label: {
HStack(spacing: 8) {
Image(systemName: "plus")
.font(.system(size: 15, weight: .semibold))
Text("开始创作")
.font(.system(size: 16, weight: .semibold))
}
.foregroundStyle(.white)
.frame(maxWidth: .infinity)
.frame(height: 46)
.background(
RoundedRectangle(cornerRadius: 8, style: .continuous)
.fill(Color(red: 0.10, green: 0.28, blue: 0.48))
)
}
.buttonStyle(.plain)
Button { onImport() } label: {
HStack(spacing: 8) {
Image(systemName: "square.and.arrow.down")
.font(.system(size: 14, weight: .semibold))
Text("导入工程")
.font(.system(size: 16, weight: .semibold))
}
.foregroundStyle(Color(white: 0.88))
.frame(maxWidth: .infinity)
.frame(height: 46)
.background(
RoundedRectangle(cornerRadius: 8, style: .continuous)
.fill(Color(white: 0.16))
)
}
.buttonStyle(.plain)
}
.padding(.horizontal, 18)
}
private var tabBar: some View {
VStack(spacing: 0) {
HStack(spacing: 0) {
tabItem("我的项目", active: true, dot: false)
tabItem("迷你模式", active: false, dot: false)
tabItem("学习中心", active: false, dot: true)
}
Rectangle()
.fill(Color(white: 0.18))
.frame(height: 0.6)
}
.padding(.top, 26)
}
private func tabItem(_ title: String, active: Bool, dot: Bool) -> some View {
VStack(spacing: 8) {
HStack(spacing: 6) {
if dot {
Image(systemName: "book")
.font(.system(size: 13, weight: .medium))
.foregroundStyle(active ? ink : dim)
}
Text(title)
.font(.system(size: 17, weight: active ? .semibold : .regular))
.foregroundStyle(active ? ink : dim)
}
.overlay(alignment: .topTrailing) {
if dot {
Circle()
.fill(Color.red)
.frame(width: 7, height: 7)
.offset(x: 10, y: -2)
}
}
Rectangle()
.fill(active ? ink : Color.clear)
.frame(height: 2)
.padding(.horizontal, 16)
}
.frame(maxWidth: .infinity)
.contentShape(Rectangle())
.onTapGesture {
if !active {
pop("\(title)：当前版本未接入")
}
}
}
private var sortBar: some View {
HStack(spacing: 12) {
Image(systemName: "list.dash")
.font(.system(size: 16, weight: .semibold))
.foregroundStyle(Color(red: 0.35, green: 0.62, blue: 0.95))
Spacer(minLength: 0)
HStack(spacing: 6) {
Text("时间")
.font(.system(size: 15))
Image(systemName: "arrow.down")
.font(.system(size: 13, weight: .semibold))
}
.foregroundStyle(Color(white: 0.66))
Spacer(minLength: 0)
Text("管理")
.font(.system(size: 15))
.foregroundStyle(Color(white: 0.66))
}
.padding(.horizontal, 16)
.frame(height: 38)
.background(barBlue)
}
private var projectRow: some View {
HStack(spacing: 12) {
RoundedRectangle(cornerRadius: 6, style: .continuous)
.fill(Color(red: 0.18, green: 0.34, blue: 0.55))
.frame(width: 46, height: 46)
.overlay(
Image(systemName: "film")
.font(.system(size: 18))
.foregroundStyle(.white.opacity(0.85))
)
VStack(alignment: .leading, spacing: 3) {
Text("浮笙版")
.font(.system(size: 16, weight: .semibold))
.foregroundStyle(Color(red: 0.35, green: 0.62, blue: 0.95))
Text("示例工程 · 0 个片段")
.font(.system(size: 12))
.foregroundStyle(dim)
}
Spacer(minLength: 0)
Button { showContact = true } label: {
Image(systemName: "ellipsis")
.font(.system(size: 16, weight: .semibold))
.rotationEffect(.degrees(90))
.foregroundStyle(Color(white: 0.6))
.frame(width: 36, height: 36)
}
.buttonStyle(.plain)
}
.padding(.horizontal, 12)
.padding(.vertical, 10)
.background(
RoundedRectangle(cornerRadius: 8, style: .continuous)
.fill(cardFill)
)
}
private var contactDialog: some View {
ZStack {
Color.black.opacity(0.55)
.ignoresSafeArea()
.onTapGesture { showContact = false }
VStack(spacing: 0) {
Text("浮笙联系方式")
.font(.system(size: 19, weight: .bold))
.foregroundStyle(.white)
.padding(.top, 20)
.padding(.bottom, 14)
VStack(alignment: .leading, spacing: 7) {
Text("此版本为专业版，更新渠道如下")
Text("浮笙集团官网：www.fsapk.cn")
Text("置荒个人官网：www.zhustudio.top")
Text("群①：834092247  群②：12699536")
Text("群⑤：959806417  群⑥：690485215")
Text("若跳转失败请手动搜索群号：834092247")
}
.font(.system(size: 14))
.foregroundStyle(Color(white: 0.88))
.frame(maxWidth: .infinity, alignment: .leading)
.padding(.horizontal, 18)
.padding(.bottom, 18)
HStack(spacing: 12) {
Button { showContact = false } label: {
Text("取消")
.font(.system(size: 16, weight: .medium))
.foregroundStyle(.white)
.frame(maxWidth: .infinity)
.frame(height: 44)
.background(
RoundedRectangle(cornerRadius: 6, style: .continuous)
.fill(Color(white: 0.36))
)
}
.buttonStyle(.plain)
Button {
showContact = false
pop("请手动在 QQ 搜索群号 834092247")
} label: {
Text("启动QQ")
.font(.system(size: 16, weight: .medium))
.foregroundStyle(.white)
.frame(maxWidth: .infinity)
.frame(height: 44)
.background(
RoundedRectangle(cornerRadius: 6, style: .continuous)
.fill(Color(red: 0.92, green: 0.24, blue: 0.24))
)
}
.buttonStyle(.plain)
}
.padding(.horizontal, 18)
.padding(.bottom, 18)
}
.frame(maxWidth: 300)
.background(
RoundedRectangle(cornerRadius: 12, style: .continuous)
.fill(Color(white: 0.17))
)
}
}
private func pop(_ msg: String) {
withAnimation { toast = msg }
DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) {
withAnimation { toast = nil }
}
}
}