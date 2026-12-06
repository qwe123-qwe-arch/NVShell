import SwiftUI
import UIKit

final class NVUnityDelegate: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        if NVUnityLoad() {
            NVUnityBoot(launchOptions)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { NVUnityShow() }
        }
        return true
    }
}

@main
struct NVShellApp: App {
    @UIApplicationDelegateAdaptor(NVUnityDelegate.self) private var unityDelegate

    var body: some Scene {
        WindowGroup {
            NVMaxHomeShell()
        }
    }
}
