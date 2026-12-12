// Kitae for iPhone
// SPDX-License-Identifier: GPL-3.0-or-later

import SwiftUI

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
    /// Whether the drag going on is sideways, decided as it starts, so scrolling up and down
    /// never moves the row.
    @State private var isSideways: Bool?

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
            .simultaneousGesture(
                DragGesture(minimumDistance: 20, coordinateSpace: .local)
                    .onChanged { value in
                        if isSideways == nil {
                            isSideways = abs(value.translation.width) > abs(value.translation.height) * 1.5
                        }
                        guard isSideways == true else { return }
                        offset = min(0, value.translation.width)
                    }
                    .onEnded { value in
                        defer { isSideways = nil }
                        guard isSideways == true else { return }
                        let far = -value.translation.width > width / 3
                        let flicked = value.predictedEndTranslation.width < -width
                        if far || flicked {
                            withAnimation(.easeOut(duration: 0.2)) {
                                offset = -width
                                onDelete()
                            }
                        } else {
                            withAnimation(.spring(duration: 0.25)) { offset = 0 }
                        }
                    }
            )
    }
}
