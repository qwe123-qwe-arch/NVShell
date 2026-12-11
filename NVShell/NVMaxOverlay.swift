import SwiftUI

@objc class NVOverlayFactory: NSObject {
    @objc static func makeViewController() -> UIViewController {
        // 完整原生界面：首页 + 工程列表 + 导入 + 人偶登录 + 新世界 + 关于我们
        let vc = UIHostingController(rootView: NVMaxHomeShell())
        vc.overrideUserInterfaceStyle = .light
        vc.view.backgroundColor = .white
        return vc
    }
}

@objc class NVMaxHomeFactory: NSObject {
    @objc static func makeViewController() -> UIViewController {
        return NVOverlayFactory.makeViewController()
    }
}

struct NVOverlayHome: View {
    var body: some View {
        NVMaxHomeShell()
    }
}
