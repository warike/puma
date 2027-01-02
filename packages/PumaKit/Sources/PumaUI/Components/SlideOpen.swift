import SwiftUI

/// On touch, a row slides under a finger drawn to the left and shows what can be done with it at its end; drawn back,
/// or a press on one of them, and it closes. The row offers the same to VoiceOver as its actions, so no one has to swipe;
/// the actions behind it are hidden from VoiceOver.
/// A page scrolls up and down as before: only a drag that goes more across than down moves the row.
struct SlideOpen<Actions: View>: ViewModifier {
    let actions: Actions
    @State private var isOpen = false
    @State private var width: CGFloat = 0
    @GestureState private var drag: CGFloat = 0
    @Environment(\.accessibilityReduceMotion) private var isStill

    /// Whether a drag of `across` points (negative to the left) leaves the row open, with actions `width` wide.
    static func opens(after across: CGFloat, width: CGFloat, wasOpen: Bool) -> Bool {
        let shown = (wasOpen ? width : 0) - across
        return shown > width / 2
    }

    /// How far the row stands to the left: never to the right, never further than its actions and a little more.
    static func shift(across: CGFloat, width: CGFloat, isOpen: Bool) -> CGFloat {
        let shown = (isOpen ? width : 0) - across
        return -min(max(shown, 0), width + Space.l)
    }

    func body(content: Content) -> some View {
        let shift = Self.shift(across: drag, width: width, isOpen: isOpen)
        // Its own ground only while it is moved, so the card's round corners show at rest; the actions stay in the row.
        content.background(shift < 0 ? Palette.card : .clear).offset(x: shift)
            .background(alignment: .trailing) {
                HStack(spacing: 0) { actions }.simultaneousGesture(TapGesture().onEnded { isOpen = false })
                    .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
                    .opacity(shift < 0 ? 1 : 0).accessibilityHidden(true)
            }
            .clipped()
            .simultaneousGesture(
                DragGesture(minimumDistance: Space.m)
                    .updating($drag) { value, drag, _ in if abs(value.translation.width) > abs(value.translation.height) { drag = value.translation.width } }
                    .onEnded { value in
                        guard abs(value.translation.width) > abs(value.translation.height) else { return }
                        isOpen = Self.opens(after: value.translation.width, width: width, wasOpen: isOpen)
                    }
            )
            .animation(Motion.slide(isStill: isStill), value: isOpen)
    }
}

extension View {
    /// What can be done with a row, shown when it slides to the left under a finger.
    func slidesOpen(@ViewBuilder _ actions: () -> some View) -> some View { modifier(SlideOpen(actions: actions())) }
}
