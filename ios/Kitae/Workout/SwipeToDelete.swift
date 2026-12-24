// Kitae for iPhone
// SPDX-License-Identifier: GPL-3.0-or-later

import SwiftUI
import UIKit

extension View {
    /// Swiping the view to the left deletes it, as swiping a set does in the plan editor: it
    /// slides over red, and letting go past a third of its width, or flicking it, deletes it.
    /// For rows in a scroll view, where List's swipe actions aren't available.
    func swipeToDelete(_ onDelete: @escaping () -> Void) -> some View {
        modifier(SwipeToDelete(onDelete: onDelete))
    }
}

private struct SwipeToDelete: ViewModifier {
    let onDelete: () -> Void

    @State private var offset: CGFloat = 0
    @State private var width: CGFloat = 0

    func body(content: Content) -> some View {
        content
            .offset(x: offset)
            // Behind the row where it was, so the red shows only where the row has slid away.
            .background(alignment: .trailing) {
                if offset < 0 {
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(.red)
                        .overlay(alignment: .trailing) {
                            Image(systemName: "trash")
                                .font(.system(size: 17, weight: .semibold))
                                .foregroundStyle(.white)
                                .padding(.trailing, 18)
                        }
                        .frame(width: -offset)
                        .accessibilityHidden(true)
                }
            }
            .onGeometryChange(for: CGFloat.self, of: \.size.width) { width = $0 }
            .contentShape(.rect)
            .gesture(
                LeftwardPan { moved in
                    offset = min(0, moved)
                } onEnd: { moved, velocity in
                    let far = -moved > width / 3
                    let flicked = moved + velocity * 0.25 < -width
                    if far || flicked {
                        withAnimation(.easeOut(duration: 0.2)) {
                            offset = -width
                            onDelete()
                        }
                    } else {
                        putBack()
                    }
                } onCancel: {
                    putBack()
                }
            )
    }

    private func putBack() {
        withAnimation(.spring(duration: 0.25)) { offset = 0 }
    }
}

/// A drag that starts to the left. Any other is left to the scroll view, and once this one starts,
/// the scroll view stays still and the row's buttons don't take the touch as a tap.
///
/// With SwiftUI's DragGesture alongside the scroll view's, a button that slides along under the
/// finger is pressed when it's let go, so a short swipe from the checkmark ticked the set off.
private struct LeftwardPan: UIGestureRecognizerRepresentable {
    /// How far the finger has moved sideways, below 0 to the left.
    let onChange: (CGFloat) -> Void
    /// How far it had moved when it was let go, and how fast it was going, in points a second.
    let onEnd: (CGFloat, CGFloat) -> Void
    let onCancel: () -> Void

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator {
        Coordinator()
    }

    func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer {
        let pan = UIPanGestureRecognizer()
        pan.maximumNumberOfTouches = 1
        pan.delegate = context.coordinator
        return pan
    }

    func handleUIGestureRecognizerAction(_ pan: UIPanGestureRecognizer, context: Context) {
        let moved = pan.translation(in: pan.view).x
        switch pan.state {
        case .began, .changed: onChange(moved)
        case .ended: onEnd(moved, pan.velocity(in: pan.view).x)
        case .cancelled, .failed: onCancel()
        default: break
        }
    }

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        func gestureRecognizerShouldBegin(_ recognizer: UIGestureRecognizer) -> Bool {
            guard let pan = recognizer as? UIPanGestureRecognizer else { return false }
            let velocity = pan.velocity(in: pan.view)
            return velocity.x < 0 && abs(velocity.x) > abs(velocity.y)
        }
    }
}
