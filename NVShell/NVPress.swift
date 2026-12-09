import SwiftUI
import UIKit

// 按压缩放 + 回弹动画
struct NVPressStyle: ButtonStyle {
    var scale: CGFloat = 0.94
    var opacity: Double = 0.94
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? scale : 1.0)
            .opacity(configuration.isPressed ? opacity : 1.0)
            .animation(.spring(response: 0.26, dampingFraction: 0.62),
                       value: configuration.isPressed)
    }
}

enum NVHaptic {
    static func tap() {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }
}
