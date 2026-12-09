import SwiftUI
import UIKit

struct NVPressEffect: ViewModifier {
    @State private var pressed = false
    var scale: CGFloat = 0.95
    func body(content: Content) -> some View {
        content
            .scaleEffect(pressed ? scale : 1)
            .opacity(pressed ? 0.85 : 1)
            .animation(.spring(response: 0.28, dampingFraction: 0.62), value: pressed)
            .simultaneousGesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { _ in
                        if !pressed {
                            pressed = true
                            let g = UIImpactFeedbackGenerator(style: .light)
                            g.prepare()
                            g.impactOccurred()
                        }
                    }
                    .onEnded { _ in pressed = false }
            )
    }
}

extension View {
    func nvPress(_ scale: CGFloat = 0.95) -> some View { modifier(NVPressEffect(scale: scale)) }
}
