import SwiftUI

@objc(NVWorldBridge) class NVWorldBridge : NSObject {
    @objc static func makeVC() -> UIViewController {
        let vc = UIHostingController(rootView: NVMaxWorldView())
        vc.overrideUserInterfaceStyle = .light
        vc.view.backgroundColor = UIColor(white: 0.973, alpha: 1)
        vc.modalPresentationStyle = .fullScreen
        return vc
    }
}
