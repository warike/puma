import SwiftUI

/// The one place that follows the pointer: lights a control the same way everywhere, and tells who asks. One that is
/// turned off does not light.
struct Highlight: ViewModifier {
    let radius: CGFloat
    let lit: Color
    let rest: Color
    let onPoint: (Bool) -> Void
    @State private var isLit = false
    @Environment(\.isEnabled) private var isEnabled

    func body(content: Content) -> some View {
        content.background(isLit && isEnabled ? lit : rest, in: .rect(cornerRadius: radius)).contentShape(.rect(cornerRadius: radius))
            .onHover { isPointed in
                isLit = isPointed
                onPoint(isPointed)
            }
    }
}

extension View {
    public func hoverHighlight(radius: CGFloat = Metrics.controlRadius, isSelected: Bool = false, onPoint: @escaping (Bool) -> Void = { _ in }) -> some View {
        modifier(Highlight(radius: radius, lit: isSelected ? Palette.edge : Palette.edge.opacity(Opacity.quiet), rest: isSelected ? Palette.edge : .clear, onPoint: onPoint))
    }

    /// Follows the pointer without lighting anything.
    public func onPoint(_ change: @escaping (Bool) -> Void) -> some View { contentShape(.rect).onHover(perform: change) }
}
