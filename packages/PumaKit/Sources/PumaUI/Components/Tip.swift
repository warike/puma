import SwiftUI

/// The black label above or below what the pointer is on.
struct Tip: ViewModifier {
    let text: String
    let isBelow: Bool
    let edge: HorizontalAlignment
    @Environment(\.showsAllTips) private var showsAll
    @State private var isPointed = false

    private var isShown: Bool { isPointed || showsAll }

    func body(content: Content) -> some View {
        content.onHover { isPointed = $0 }
            .overlay(alignment: Alignment(horizontal: edge, vertical: isBelow ? .bottom : .top)) {
                if isShown {
                    Text(text).font(Typeface.body).foregroundStyle(Palette.onTip).padding(.horizontal, Space.m).frame(height: Metrics.tip)
                        .background(Palette.tip, in: .rect(cornerRadius: Metrics.controlRadius))
                        .overlay(RoundedRectangle(cornerRadius: Metrics.controlRadius).strokeBorder(Palette.tipEdge))
                        .fixedSize().offset(y: (Metrics.tip + Space.s) * (isBelow ? 1 : -1)).allowsHitTesting(false).arrives(.veil)
                }
            }
            .zIndex(isShown ? 1 : 0).accessibilityLabel(text)
    }
}

// A key by hand, not `@Entry`: its macro comes with Xcode only, and the app also builds with the Command Line Tools.
private struct ShowsAllTips: EnvironmentKey { static let defaultValue = false }

extension EnvironmentValues {
    /// For a picture of a page with every label out.
    public var showsAllTips: Bool {
        get { self[ShowsAllTips.self] }
        set { self[ShowsAllTips.self] = newValue }
    }
}

extension View {
    /// Names a control, for the eye and for VoiceOver. `edge`: the side of the control the label lines up with.
    public func tip(_ text: String, isBelow: Bool = false, edge: HorizontalAlignment = .center) -> some View {
        modifier(Tip(text: text, isBelow: isBelow, edge: edge))
    }
}
