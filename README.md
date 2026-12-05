# NV Shell

NodeVideo（`com.winter.nodevideo`，NV MAX）的 iOS 界面移植壳。

原包为 Unity + IL2CPP 应用（`libil2cpp.so` 93MB / `libunity.so` 22MB，另有 VMP 加固库），
界面由 Unity 渲染，Android 侧没有原生 View 树可抄，无法直接转成 IPA。

本工程是按它交互结构重写的 SwiftUI 版本：节点画布、参数面板、特效面板、时间线、预览区。
预览与时间线是真实可用的（AVPlayer + 相册导入 + 拖动定位），变换参数实时作用于画面；
节点与特效为界面层，不含 NodeVideo 的渲染引擎。

## 构建

```bash
brew install xcodegen
xcodegen generate
open NVShell.xcodeproj
```

无 Mac 时推代码触发 Actions，产物在 Release 里。
