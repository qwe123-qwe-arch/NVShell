import SwiftUI
import PhotosUI
import UniformTypeIdentifiers
let nvMaxBlue = Color(red: 0.24, green: 0.54, blue: 0.98)
let nvMaxInk = Color(white: 0.10)
let nvMaxGray = Color(white: 0.52)
let nvMaxPage = Color(white: 0.973)
struct NVMaxCard<Content: View>: View {
let content: Content
init(@ViewBuilder content: () -> Content) {
self.content = content()
}
var body: some View {
VStack(spacing: 0) { content }
.background(
RoundedRectangle(cornerRadius: 20, style: .continuous)
.fill(Color.white)
)
}
}
struct NVMaxHairline: View {
var leading: CGFloat = 58
var body: some View {
Rectangle()
.fill(Color(white: 0.915))
.frame(height: 0.6)
.padding(.leading, leading)
}
}
struct NVMaxRow: View {
let icon: String
let title: String
var subtitle: String = ""
var value: String? = nil
var chevron: Bool = true
var action: () -> Void = {}
var body: some View {
Button(action: action) {
HStack(spacing: 14) {
Image(systemName: icon)
.font(.system(size: 22, weight: .regular))
.foregroundStyle(nvMaxBlue)
.frame(width: 28, height: 28)
VStack(alignment: .leading, spacing: 3) {
Text(title)
.font(.system(size: 18, weight: .semibold))
.foregroundStyle(nvMaxInk)
if !subtitle.isEmpty {
Text(subtitle)
.font(.system(size: 13.5))
.foregroundStyle(nvMaxGray)
}
}
Spacer(minLength: 4)
if let value {
Text(value)
.font(.system(size: 15))
.foregroundStyle(nvMaxGray)
}
if chevron {
Image(systemName: "chevron.right")
.font(.system(size: 14, weight: .semibold))
.foregroundStyle(Color(white: 0.66))
}
}
.padding(.horizontal, 16)
.padding(.vertical, 15)
.contentShape(Rectangle())
}
.buttonStyle(.plain)
}
}
struct NVMaxAvatar: View {
var size: CGFloat = 44
var body: some View {
ZStack {
Circle().fill(Color(white: 0.965))
Image(systemName: "person.fill")
.font(.system(size: size * 0.46))
.foregroundStyle(Color(white: 0.60))
.offset(y: size * 0.05)
VStack(spacing: -size * 0.05) {
Text("z")
.font(.system(size: size * 0.23, weight: .bold))
.foregroundStyle(Color(white: 0.42))
Text("z")
.font(.system(size: size * 0.16, weight: .bold))
.foregroundStyle(Color(white: 0.55))
}
.offset(x: size * 0.10, y: -size * 0.14)
}
.frame(width: size, height: size)
.clipShape(Circle())
}
}
struct NVMaxWorldView: View {
@Environment(\.dismiss) private var dismiss
@State private var showLoginMethod = false
@State private var showThemeMenu = false
@State private var showStatusMenu = false
@State private var showCopyright = false
@State private var showTrash = false
@State private var showAboutUs = false
@State private var theme = "MiuiX"
@State private var statusMode = "Unity 模式"
@State private var toast: String?
var body: some View {
ZStack(alignment: .bottomTrailing) {
nvMaxPage.ignoresSafeArea()
ScrollView {
VStack(alignment: .leading, spacing: 14) {
topBar
Text("新世界")
.font(.system(size: 33, weight: .bold))
.foregroundStyle(nvMaxInk)
.padding(.top, 2)
loginCard
groupOne
groupTwo
groupThree
Color.clear.frame(height: 96)
}
.padding(.horizontal, 16)
.padding(.top, 4)
}
.scrollIndicators(.hidden)
bellButton
.padding(.trailing, 22)
.padding(.bottom, 30)
}
.overlay {
if showThemeMenu {
NVMaxOptionOverlay(options: ["默认", "MiuiX"], selected: $theme, presented: $showThemeMenu)
}
if showStatusMenu {
NVMaxOptionOverlay(options: ["自动模式（推荐）", "Unity 模式"], selected: $statusMode, presented: $showStatusMenu)
}
}
.overlay(alignment: .top) { toastBar }
.sheet(isPresented: $showLoginMethod) {
NVMaxLoginMethodSheet()
}
.fullScreenCover(isPresented: $showCopyright) {
NVMaxCopyrightView()
}
.fullScreenCover(isPresented: $showTrash) {
NVMaxTrashView()
}
.fullScreenCover(isPresented: $showAboutUs) {
NVMaxAboutUsView()
}
}
private var topBar: some View {
HStack {
Button { dismiss() } label: {
Image(systemName: "chevron.left")
.font(.system(size: 19, weight: .semibold))
.foregroundStyle(nvMaxInk)
.frame(width: 40, height: 40, alignment: .leading)
}
.buttonStyle(.plain)
Spacer()
Button { pop("更多设置暂未开放") } label: {
Image(systemName: "ellipsis")
.font(.system(size: 19, weight: .semibold))
.rotationEffect(.degrees(90))
.foregroundStyle(nvMaxInk)
.frame(width: 40, height: 40, alignment: .trailing)
}
.buttonStyle(.plain)
}
}
private var loginCard: some View {
Button { showLoginMethod = true } label: {
HStack(spacing: 16) {
NVMaxAvatar(size: 54)
VStack(alignment: .leading, spacing: 4) {
Text("点击登录")
.font(.system(size: 21, weight: .bold))
.foregroundStyle(nvMaxInk)
Text("登录后即可体验更多功能")
.font(.system(size: 14))
.foregroundStyle(nvMaxGray)
}
Spacer(minLength: 0)
}
.padding(.horizontal, 18)
.padding(.vertical, 18)
.background(
RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Color.white)
)
}
.buttonStyle(.plain)
}
private var groupOne: some View {
NVMaxCard {
NVMaxRow(icon: "ellipsis.circle", title: "悬浮球", subtitle: "可配置NV悬浮球显示状态") {
pop("悬浮球：当前为常驻显示")
}
NVMaxHairline()
NVMaxRow(icon: "c.circle", title: "去除版权", subtitle: "一键移除工程版权信息") {
showCopyright = true
}
NVMaxHairline()
NVMaxRow(icon: "trash", title: "回收站", subtitle: "可找到已从 NV 删除的项目") {
showTrash = true
}
}
}
private var groupTwo: some View {
NVMaxCard {
NVMaxRow(icon: "house", title: "主题风格", subtitle: "选择NV首页的主题风格", value: theme) {
showThemeMenu = true
}
NVMaxHairline()
NVMaxRow(icon: "rectangle", title: "状态栏模式", subtitle: "选择状态栏显示策略", value: statusMode) {
showStatusMenu = true
}
}
}
private var groupThree: some View {
NVMaxCard {
NVMaxRow(icon: "envelope", title: "意见反馈", subtitle: "提交问题、使用建议或反馈") {
pop("反馈通道：可在 QQ 群提交")
}
NVMaxHairline()
NVMaxRow(icon: "text.bubble", title: "留言板", subtitle: "软件的公共留言板") {
pop("留言板需要联网加载")
}
NVMaxHairline()
NVMaxRow(icon: "info.circle", title: "关于我们", subtitle: "查看软件信息及相关说明") {
showAboutUs = true
}
}
}
private var bellButton: some View {
Button { pop("暂无新消息") } label: {
ZStack {
Circle()
.fill(Color.white)
.frame(width: 64, height: 64)
.shadow(color: Color.black.opacity(0.14), radius: 12, y: 5)
Circle()
.fill(nvMaxBlue)
.frame(width: 56, height: 56)
Image(systemName: "bell.fill")
.font(.system(size: 22, weight: .semibold))
.foregroundStyle(.white)
}
}
.buttonStyle(.plain)
}
@ViewBuilder private var toastBar: some View {
if let toast {
Text(toast)
.font(.system(size: 14))
.foregroundStyle(.white)
.padding(.horizontal, 16)
.padding(.vertical, 10)
.background(Capsule().fill(Color.black.opacity(0.78)))
.padding(.top, 54)
.transition(.opacity)
}
}
private func pop(_ msg: String) {
withAnimation { toast = msg }
DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
withAnimation { toast = nil }
}
}
}
struct NVMaxOptionOverlay: View {
let options: [String]
@Binding var selected: String
@Binding var presented: Bool
var body: some View {
ZStack {
Color.black.opacity(0.26)
.ignoresSafeArea()
.onTapGesture { presented = false }
VStack(spacing: 0) {
ForEach(options, id: \.self) { opt in
Button {
selected = opt
presented = false
} label: {
HStack(spacing: 8) {
Text(opt)
.font(.system(size: 17, weight: selected == opt ? .medium : .regular))
.foregroundStyle(selected == opt ? nvMaxBlue : nvMaxInk)
Spacer(minLength: 0)
if selected == opt {
Image(systemName: "checkmark")
.font(.system(size: 15, weight: .semibold))
.foregroundStyle(nvMaxBlue)
}
}
.padding(.horizontal, 20)
.frame(height: 58)
.contentShape(Rectangle())
}
.buttonStyle(.plain)
if opt != options.last {
Rectangle().fill(Color(white: 0.94)).frame(height: 0.5).padding(.leading, 20)
}
}
}
.frame(width: 258)
.background(
RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.white)
)
.shadow(color: Color.black.opacity(0.14), radius: 22, y: 8)
}
.transition(.opacity)
}
}
struct NVMaxLoginMethodSheet: View {
@Environment(\.dismiss) private var dismiss
@State private var hint: String?
var body: some View {
VStack(spacing: 0) {
Text("选择登录方式")
.font(.system(size: 19, weight: .bold))
.foregroundStyle(nvMaxInk)
.padding(.top, 24)
.padding(.bottom, 20)
Button {
hint = "QQ 登录需要账号服务联网，当前版本未接入"
} label: {
HStack(spacing: 14) {
ZStack {
RoundedRectangle(cornerRadius: 12, style: .continuous)
.fill(Color.black)
.frame(width: 48, height: 48)
Text("Q")
.font(.system(size: 24, weight: .heavy, design: .rounded))
.foregroundStyle(.white)
}
VStack(alignment: .leading, spacing: 3) {
Text("QQ 登录")
.font(.system(size: 20, weight: .semibold))
.foregroundStyle(nvMaxInk)
Text("使用 QQ 账号一键登录")
.font(.system(size: 13.5))
.foregroundStyle(nvMaxGray)
}
Spacer(minLength: 0)
Image(systemName: "chevron.right")
.font(.system(size: 14, weight: .semibold))
.foregroundStyle(Color(white: 0.66))
}
.padding(.horizontal, 22)
.padding(.vertical, 14)
.contentShape(Rectangle())
}
.buttonStyle(.plain)
Button { dismiss() } label: {
Text("取消")
.font(.system(size: 17, weight: .medium))
.foregroundStyle(nvMaxInk)
.frame(maxWidth: .infinity)
.frame(height: 54)
.background(
RoundedRectangle(cornerRadius: 27, style: .continuous)
.fill(Color(white: 0.945))
)
}
.buttonStyle(.plain)
.padding(.horizontal, 22)
.padding(.top, 42)
.padding(.bottom, 24)
}
.presentationBackground(Color(white: 0.97))
.presentationDetents([.height(330)])
.alert("提示", isPresented: Binding(get: { hint != nil }, set: { if !$0 { hint = nil } })) {
Button("好") { hint = nil }
} message: {
Text(hint ?? "")
}
}
}
struct NVMaxCopyrightView: View {
@Environment(\.dismiss) private var dismiss
var body: some View {
ZStack {
nvMaxPage.ignoresSafeArea()
VStack(spacing: 0) {
HStack {
Button { dismiss() } label: {
Image(systemName: "chevron.left")
.font(.system(size: 19, weight: .semibold))
.foregroundStyle(nvMaxInk)
.frame(width: 40, height: 40, alignment: .leading)
}
.buttonStyle(.plain)
Spacer()
Text("去除版权")
.font(.system(size: 19, weight: .semibold))
.foregroundStyle(nvMaxInk)
.padding(.trailing, 40)
Spacer()
}
Spacer()
Image(systemName: "info.circle")
.font(.system(size: 52, weight: .regular))
.foregroundStyle(nvMaxBlue)
Text("请先登录账号再使用该功能")
.font(.system(size: 21, weight: .bold))
.foregroundStyle(nvMaxInk)
.padding(.top, 22)
Spacer()
Spacer()
}
.padding(.horizontal, 16)
}
}
}
struct NVMaxTrashView: View {
@Environment(\.dismiss) private var dismiss
var body: some View {
ZStack {
nvMaxPage.ignoresSafeArea()
VStack(spacing: 0) {
HStack(spacing: 14) {
Button { dismiss() } label: {
Image(systemName: "chevron.left")
.font(.system(size: 19, weight: .semibold))
.foregroundStyle(nvMaxInk)
.frame(width: 40, height: 40, alignment: .leading)
}
.buttonStyle(.plain)
Spacer()
Text("回收站")
.font(.system(size: 19, weight: .semibold))
.foregroundStyle(nvMaxInk)
Spacer()
Image(systemName: "line.3.horizontal.decrease")
.font(.system(size: 18, weight: .semibold))
.foregroundStyle(nvMaxInk)
Image(systemName: "ellipsis")
.font(.system(size: 18, weight: .semibold))
.rotationEffect(.degrees(90))
.foregroundStyle(nvMaxInk)
.padding(.leading, 6)
}
.padding(.trailing, 2)
Spacer()
VStack(spacing: 8) {
Text("回收站为空")
.font(.system(size: 21, weight: .bold))
.foregroundStyle(nvMaxInk)
Text("从 NV 首页删除的工程会保存在这里")
.font(.system(size: 14))
.foregroundStyle(nvMaxGray)
}
Spacer()
Spacer()
}
.padding(.horizontal, 16)
}
}
}
struct NVMaxAboutUsView: View {
@Environment(\.dismiss) private var dismiss
@State private var showContributors = false
@State private var showLicenses = false
@State private var alertText: String?
private let gradient = LinearGradient(
colors: [
Color(red: 0.96, green: 0.94, blue: 1.00),
Color(red: 0.91, green: 0.88, blue: 0.99),
Color(red: 0.93, green: 0.95, blue: 1.00)
],
startPoint: .top,
endPoint: .bottom
)
var body: some View {
ZStack {
gradient.ignoresSafeArea()
ScrollView {
VStack(spacing: 16) {
topBar
NVMaxChibi(kind: .cat, size: 168)
.padding(.top, 8)
Text("NodeVideo MAX")
.font(.system(size: 32, weight: .bold))
.foregroundStyle(nvMaxInk)
.padding(.bottom, 6)
infoCard
sectionTitle("开发")
devCard
sectionTitle("交流")
NVMaxCard {
NVMaxRow(icon: "bubble.left.and.bubble.right", title: "QQ交流群", subtitle: "", value: nil, chevron: true) {
alertText = "QQ 交流群：请在 QQ 搜索 NV MAX 交流群"
}
NVMaxHairline()
NVMaxRow(icon: "dot.radiowaves.left.and.right", title: "QQ频道", subtitle: "") {
alertText = "QQ 频道：请在 QQ 频道搜索 NV MAX"
}
}
sectionTitle("其它")
NVMaxCard {
NVMaxRow(icon: "hand.raised", title: "隐私政策") { showLicenses = true }
NVMaxHairline()
NVMaxRow(icon: "doc.text", title: "用户协议") { showLicenses = true }
NVMaxHairline()
NVMaxRow(icon: "shippingbox", title: "开源引用") { showLicenses = true }
}
Text("© 2026 听冬 · NV Plugin V4")
.font(.system(size: 13))
.foregroundStyle(nvMaxGray)
.padding(.top, 6)
.padding(.bottom, 26)
}
.padding(.horizontal, 16)
.padding(.top, 4)
}
.scrollIndicators(.hidden)
}
.sheet(isPresented: $showContributors) {
NVMaxContributorsSheet()
}
.fullScreenCover(isPresented: $showLicenses) {
NVMaxAboutView()
}
.alert("提示", isPresented: Binding(get: { alertText != nil }, set: { if !$0 { alertText = nil } })) {
Button("好") { alertText = nil }
} message: {
Text(alertText ?? "")
}
}
private var topBar: some View {
HStack {
Button { dismiss() } label: {
Image(systemName: "chevron.left")
.font(.system(size: 19, weight: .semibold))
.foregroundStyle(nvMaxInk)
.frame(width: 40, height: 40, alignment: .leading)
}
.buttonStyle(.plain)
Spacer()
Text("关于我们")
.font(.system(size: 19, weight: .semibold))
.foregroundStyle(nvMaxInk)
Spacer()
Color.clear.frame(width: 40, height: 40)
}
}
private var infoCard: some View {
VStack(spacing: 0) {
infoRow("软件名称", "NV MAX")
Rectangle().fill(Color(white: 0.93)).frame(height: 0.6).padding(.leading, 18)
infoRow("版本名称", "9.0.2")
Rectangle().fill(Color(white: 0.93)).frame(height: 0.6).padding(.leading, 18)
infoRow("版本代码", "26100101")
}
.background(
RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Color.white)
)
}
private func infoRow(_ k: String, _ v: String) -> some View {
HStack {
Text(k)
.font(.system(size: 16, weight: .medium))
.foregroundStyle(nvMaxInk)
Spacer()
Text(v)
.font(.system(size: 15))
.foregroundStyle(nvMaxGray)
}
.padding(.horizontal, 18)
.frame(height: 56)
}
private func sectionTitle(_ t: String) -> some View {
HStack(spacing: 8) {
RoundedRectangle(cornerRadius: 2)
.fill(nvMaxBlue)
.frame(width: 4, height: 18)
Text(t)
.font(.system(size: 21, weight: .bold))
.foregroundStyle(nvMaxInk)
Spacer()
}
.padding(.top, 6)
}
private func plainRow(_ title: String, action: @escaping () -> Void) -> some View {
Button(action: action) {
HStack {
Text(title)
.font(.system(size: 17, weight: .medium))
.foregroundStyle(nvMaxInk)
Spacer()
Image(systemName: "chevron.right")
.font(.system(size: 14, weight: .semibold))
.foregroundStyle(Color(white: 0.66))
}
.padding(.horizontal, 18)
.frame(height: 54)
.contentShape(Rectangle())
}
.buttonStyle(.plain)
}
private var devCard: some View {
NVMaxCard {
Button { } label: {
HStack(spacing: 14) {
Circle()
.fill(LinearGradient(colors: [Color(red: 0.98, green: 0.82, blue: 0.88), Color(red: 0.79, green: 0.72, blue: 0.96)], startPoint: .top, endPoint: .bottom))
.frame(width: 46, height: 46)
.overlay(Text("听").font(.system(size: 20, weight: .bold)).foregroundStyle(.white))
VStack(alignment: .leading, spacing: 3) {
Text("听冬")
.font(.system(size: 18, weight: .semibold))
.foregroundStyle(nvMaxInk)
Text("一个超级懒的二次元天才少年")
.font(.system(size: 13.5))
.foregroundStyle(nvMaxGray)
}
Spacer(minLength: 0)
Image(systemName: "chevron.right")
.font(.system(size: 14, weight: .semibold))
.foregroundStyle(Color(white: 0.66))
}
.padding(.horizontal, 16)
.padding(.vertical, 14)
.contentShape(Rectangle())
}
.buttonStyle(.plain)
NVMaxHairline()
plainRow("贡献者") { showContributors = true }
NVMaxHairline()
plainRow("更新记录") {
alertText = "9.0.2  2026.01\n• 首页与「新世界」全新 Compose 风格\n• 编辑器性能优化\n• 修复若干已知问题"
}
}
}
}
struct NVMaxContributorsSheet: View {
private struct Person: Identifiable {
let id = UUID()
let name: String
let tag: String
let note: String
let colors: [Color]
}
private var people: [Person] {
[
Person(name: "Taffy", tag: "Gay", note: "核心技术支撑，摆烂躺平的隐居人士",
colors: [Color(red: 0.85, green: 0.88, blue: 0.99), Color(red: 0.72, green: 0.76, blue: 0.97)]),
Person(name: "NodeVideo", tag: "官方", note: "本软件为NV官方底包二改而来",
colors: [Color(white: 0.22), Color(white: 0.08)]),
Person(name: "雾羽y", tag: "农村人", note: "疑似没有bug也能找出bug🥺",
colors: [Color(red: 0.72, green: 0.86, blue: 0.99), Color(red: 0.28, green: 0.52, blue: 0.92)])
]
}
var body: some View {
VStack(spacing: 0) {
Text("贡献者")
.font(.system(size: 19, weight: .bold))
.foregroundStyle(nvMaxInk)
.padding(.top, 22)
.padding(.bottom, 10)
ForEach(people) { p in
HStack(spacing: 14) {
Circle()
.fill(LinearGradient(colors: p.colors, startPoint: .topLeading, endPoint: .bottomTrailing))
.frame(width: 48, height: 48)
.overlay(
Text(String(p.name.prefix(1)))
.font(.system(size: 18, weight: .bold))
.foregroundStyle(.white)
)
VStack(alignment: .leading, spacing: 4) {
HStack(spacing: 8) {
Text(p.name)
.font(.system(size: 18, weight: .semibold))
.foregroundStyle(nvMaxInk)
Text(p.tag)
.font(.system(size: 11, weight: .medium))
.foregroundStyle(nvMaxBlue)
.padding(.horizontal, 7)
.padding(.vertical, 3)
.background(Color(red: 0.90, green: 0.94, blue: 1.0))
.clipShape(RoundedRectangle(cornerRadius: 5))
}
Text(p.note)
.font(.system(size: 13))
.foregroundStyle(nvMaxGray)
}
Spacer(minLength: 0)
Image(systemName: "chevron.right")
.font(.system(size: 14, weight: .semibold))
.foregroundStyle(Color(white: 0.66))
}
.padding(.horizontal, 22)
.padding(.vertical, 14)
}
Spacer(minLength: 16)
}
.presentationBackground(Color(white: 0.97))
.presentationDetents([.fraction(0.52)])
}
}
struct NVMaxLoginSheet: View {
var onGoWorld: () -> Void
@Environment(\.dismiss) private var dismiss
@State private var showLoginMethod = false
var body: some View {
VStack(spacing: 0) {
HStack(spacing: 14) {
NVMaxAvatar(size: 56)
VStack(alignment: .leading, spacing: 5) {
Text("点击登录")
.font(.system(size: 24, weight: .bold))
.foregroundStyle(nvMaxInk)
HStack(spacing: 4) {
Text("TA说 :")
.foregroundStyle(nvMaxGray)
Text("再不睡觉 我就让星星去吻你.")
.foregroundStyle(nvMaxBlue)
}
.font(.system(size: 14))
}
Spacer(minLength: 0)
}
.padding(.horizontal, 22)
.padding(.top, 30)
.contentShape(Rectangle())
.onTapGesture { showLoginMethod = true }
NVMaxWave()
.stroke(nvMaxBlue.opacity(0.55), lineWidth: 2)
.frame(height: 24)
.padding(.horizontal, 20)
.padding(.top, 16)
VStack(alignment: .leading, spacing: 18) {
HStack(spacing: 10) {
Image(systemName: "calendar")
.font(.system(size: 17, weight: .medium))
.foregroundStyle(nvMaxBlue)
.frame(width: 30, height: 30)
.background(Color(red: 0.90, green: 0.94, blue: 1.0))
.clipShape(RoundedRectangle(cornerRadius: 8))
HStack(spacing: 2) {
Text("这是您陪伴NV MAX的第")
Text("?").foregroundStyle(nvMaxBlue).fontWeight(.bold)
Text("天")
}
.font(.system(size: 16, weight: .semibold))
.foregroundStyle(nvMaxInk)
}
HStack(spacing: 10) {
Image(systemName: "square.stack.3d.up")
.font(.system(size: 17, weight: .medium))
.foregroundStyle(nvMaxBlue)
.frame(width: 30, height: 30)
.background(Color(red: 0.90, green: 0.94, blue: 1.0))
.clipShape(RoundedRectangle(cornerRadius: 8))
HStack(spacing: 2) {
Text("您共积累了")
Text("0").foregroundStyle(nvMaxBlue).fontWeight(.bold)
Text("个工程项目")
}
.font(.system(size: 16, weight: .semibold))
.foregroundStyle(nvMaxInk)
}
}
.frame(maxWidth: .infinity, alignment: .leading)
.padding(.horizontal, 24)
.padding(.top, 22)
ZStack(alignment: .bottom) {
NVMaxChibi(kind: .shark, size: 118)
.offset(x: 92, y: 34)
Button {
onGoWorld()
} label: {
Text("前往新世界")
.font(.system(size: 17, weight: .semibold))
.foregroundStyle(nvMaxInk)
.frame(maxWidth: .infinity)
.frame(height: 58)
.background(
RoundedRectangle(cornerRadius: 29, style: .continuous)
.fill(Color.white)
)
.overlay(
RoundedRectangle(cornerRadius: 29, style: .continuous)
.stroke(Color(white: 0.12), lineWidth: 1.6)
)
.padding(.horizontal, 26)
}
.buttonStyle(.plain)
.padding(.bottom, 34)
}
.padding(.top, 16)
}
.presentationBackground(Color(white: 0.97))
.presentationDetents([.fraction(0.62)])
}
}
struct NVMaxImportSheet: View {
var onVideo: (URL) -> Void
@Environment(\.dismiss) private var dismiss
@State private var showVideoPicker = false
@State private var showImagePicker = false
@State private var showZipPicker = false
@State private var videoItem: PhotosPickerItem?
@State private var imageItem: PhotosPickerItem?
@State private var message: String?
var body: some View {
VStack(spacing: 0) {
Text("选择导入方式")
.font(.system(size: 20, weight: .bold))
.foregroundStyle(nvMaxInk)
.padding(.top, 26)
.padding(.bottom, 16)
importRow(icon: "qrcode", title: "导入QR码(图片)") { showImagePicker = true }
importRow(icon: "folder", title: "导入工程包(.Zip压缩包)") { showZipPicker = true }
importRow(icon: "play.circle", title: "导入模板码(视频)") { showVideoPicker = true }
Spacer(minLength: 24)
}
.presentationBackground(Color(white: 0.97))
.presentationDetents([.height(390)])
.photosPicker(isPresented: $showVideoPicker, selection: $videoItem, matching: .videos)
.photosPicker(isPresented: $showImagePicker, selection: $imageItem, matching: .images)
.fileImporter(isPresented: $showZipPicker, allowedContentTypes: [UTType.zip]) { result in
switch result {
case .success:
message = "工程包已选中。iOS 版暂不支持解析 .zip 工程，后续版本接入。"
case .failure:
message = "未选择文件"
}
}
.onChange(of: videoItem) { _, item in
guard let item else { return }
Task {
guard let d = try? await item.loadTransferable(type: Data.self) else { return }
let url = FileManager.default.temporaryDirectory
.appendingPathComponent("clip-" + UUID().uuidString + ".mov")
try? d.write(to: url)
await MainActor.run {
dismiss()
DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
onVideo(url)
}
}
}
}
.onChange(of: imageItem) { _, item in
if item != nil {
message = "二维码图片已选中，解码功能将在后续版本接入。"
}
}
.alert("提示", isPresented: Binding(
get: { message != nil },
set: { if !$0 { message = nil } }
)) {
Button("好") { message = nil }
} message: {
Text(message ?? "")
}
}
private func importRow(icon: String, title: String, action: @escaping () -> Void) -> some View {
Button(action: action) {
HStack(spacing: 16) {
ZStack {
Circle()
.fill(Color(red: 0.90, green: 0.94, blue: 1.0))
.frame(width: 46, height: 46)
Image(systemName: icon)
.font(.system(size: 20, weight: .medium))
.foregroundStyle(nvMaxBlue)
}
Text(title)
.font(.system(size: 19, weight: .semibold))
.foregroundStyle(nvMaxInk)
Spacer(minLength: 0)
}
.padding(.horizontal, 22)
.padding(.vertical, 12)
.contentShape(Rectangle())
}
.buttonStyle(.plain)
}
}
struct NVMaxWave: Shape {
func path(in rect: CGRect) -> Path {
var p = Path()
let amp = rect.height / 2
let period = rect.width / 6
p.move(to: CGPoint(x: 0, y: rect.midY))
var x: CGFloat = 0
while x <= rect.width {
let y = rect.midY + sin((x / period) * .pi * 2) * amp
p.addLine(to: CGPoint(x: x, y: y))
x += 1.5
}
return p
}
}
struct NVMaxTri: Shape {
func path(in rect: CGRect) -> Path {
var p = Path()
p.move(to: CGPoint(x: rect.midX, y: rect.minY))
p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
p.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
p.closeSubpath()
return p
}
}
struct NVMaxChibi: View {
enum Kind {
case shark
case cat
}
var kind: Kind = .shark
var size: CGFloat = 80
private var hair: Color { Color(red: 0.56, green: 0.79, blue: 0.98) }
private var hairDeep: Color { Color(red: 0.38, green: 0.63, blue: 0.93) }
private var skin: Color { Color(red: 1.0, green: 0.94, blue: 0.90) }
var body: some View {
ZStack {
Capsule()
.fill(hairDeep)
.frame(width: size * 0.26, height: size * 0.62)
.rotationEffect(.degrees(9))
.offset(x: -size * 0.29, y: size * 0.04)
Capsule()
.fill(hairDeep)
.frame(width: size * 0.26, height: size * 0.62)
.rotationEffect(.degrees(-9))
.offset(x: size * 0.29, y: size * 0.04)
RoundedRectangle(cornerRadius: size * 0.15, style: .continuous)
.fill(Color.white)
.frame(width: size * 0.46, height: size * 0.34)
.overlay(
RoundedRectangle(cornerRadius: size * 0.15, style: .continuous)
.stroke(Color(white: 0.86), lineWidth: 1)
)
.offset(y: size * 0.36)
Circle()
.fill(hair)
.frame(width: size * 0.80, height: size * 0.80)
.offset(y: -size * 0.04)
Circle()
.fill(skin)
.frame(width: size * 0.58, height: size * 0.58)
.offset(y: -size * 0.02)
HStack(spacing: -size * 0.05) {
Circle().fill(hair).frame(width: size * 0.24)
Circle().fill(hair).frame(width: size * 0.30)
Circle().fill(hair).frame(width: size * 0.24)
}
.offset(y: -size * 0.20)
HStack(spacing: size * 0.16) {
eye
eye
}
.offset(y: size * 0.05)
HStack(spacing: size * 0.34) {
Circle()
.fill(Color(red: 1.0, green: 0.62, blue: 0.64).opacity(0.5))
.frame(width: size * 0.09)
Circle()
.fill(Color(red: 1.0, green: 0.62, blue: 0.64).opacity(0.5))
.frame(width: size * 0.09)
}
.offset(y: size * 0.14)
if kind == .cat {
NVMaxTri()
.fill(hairDeep)
.frame(width: size * 0.20, height: size * 0.22)
.rotationEffect(.degrees(-14))
.offset(x: -size * 0.23, y: -size * 0.36)
NVMaxTri()
.fill(hairDeep)
.frame(width: size * 0.20, height: size * 0.22)
.rotationEffect(.degrees(14))
.offset(x: size * 0.23, y: -size * 0.36)
} else {
NVMaxTri()
.fill(hairDeep)
.frame(width: size * 0.26, height: size * 0.28)
.offset(y: -size * 0.46)
}
}
.frame(width: size, height: size * 1.04)
}
private var eye: some View {
Circle()
.fill(Color(red: 0.18, green: 0.46, blue: 0.92))
.frame(width: size * 0.085, height: size * 0.085)
.overlay(
Circle()
.fill(Color.white)
.frame(width: size * 0.032)
.offset(x: -size * 0.014, y: -size * 0.014)
)
}
}