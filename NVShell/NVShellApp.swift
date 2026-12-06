import SwiftUI

// 入口已改由 main.mm 直接调用 UnityFramework.runUIApplicationMain，
// 由 Unity 接管 UIApplicationMain，还原原版启动链路。
enum NVShellEntry {
    static let unityDriven = true
}
