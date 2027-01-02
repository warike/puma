import SwiftUI

/// A round glyph button that floats over a page. Turned off, the main one is grey. On the Mac it stands on the page's
/// own colours; on the iPhone and the iPad in the system's glass, at least as big as a finger, growing with the text size.
public struct RoundButton: View {
    /// What it shows: a glyph, the red dot of record, or Puma's mark.
    public enum Face: Equatable { case symbol(String), record, mark }
    /// The one that matters is `main`: black on light, white on dark. `dark` is black on both, as the record button.
    public enum Tone: Sendable { case plain, main, dark }
    private let face: Face
    private let name: String
    private let tone: Tone
    private let size: Metrics.Dot
    private let act: () -> Void
    @Environment(\.isEnabled) private var isEnabled
    @ScaledMetric(relativeTo: .body) private var textScale: CGFloat = 1

    public init(_ symbol: String, _ name: String, isMain: Bool = false, act: @escaping () -> Void) {
        self.init(.symbol(symbol), name, tone: isMain ? .main : .plain, size: isMain ? .main : .floating, act: act)
    }

    public init(_ face: Face, _ name: String, tone: Tone = .plain, size: Metrics.Dot, act: @escaping () -> Void) {
        self.face = face
        self.name = name
        self.tone = tone
        self.size = size
        self.act = act
    }

    /// The Mac's text has one size.
    private var scale: CGFloat {
        #if os(macOS)
        1
        #else
        min(textScale, Metrics.Dot.mostGrowth)
        #endif
    }

    @ViewBuilder private func glyph(_ ink: Color) -> some View {
        switch face {
        case .symbol(let symbol):
            // lint:allow edge-icon measured on the circle below, whose fill is the light behind the glyph
            Image(systemName: symbol).font(Typeface.symbol(size.glyph * scale, size.weight))
        case .record: Circle().fill(Palette.Island.stop).frame(width: size.mark * scale, height: size.mark * scale)
        case .mark: BrandMark(ink: ink).scaleEffect(scale)
        }
    }

    #if os(macOS)
    public var body: some View {
        Button(action: act) { circle.contentShape(.circle) }.buttonStyle(.plain).tip(name, edge: .trailing)
    }

    private var circle: some View {
        let isStrong = tone != .plain && isEnabled, ink = isStrong ? Palette.onStrong : isEnabled ? Palette.ink : Palette.faint
        return glyph(ink).foregroundStyle(ink)
            .frame(width: size.circle, height: size.circle).edgeIcon(name)
            .background(isStrong ? Palette.strong : tone != .plain ? Palette.edge : Palette.card, in: .circle)
            .overlay(Circle().strokeBorder(tone != .plain ? .clear : Palette.edge)).castShadow(tone != .plain ? .none : .bar)
    }
    #else
    var tint: GlassTint {
        switch tone {
        case .plain: .clear
        case .main: .strong
        case .dark: .dark
        }
    }

    public var body: some View {
        Button(action: act) { circle.contentShape(.circle) }.buttonStyle(RoundPress()).tip(name, edge: .trailing)
    }

    private var circle: some View {
        let ink = isEnabled ? tint.ink : Palette.faint
        return glyph(ink).foregroundStyle(ink).frame(width: size.circle * scale, height: size.circle * scale).edgeIcon(name)
            .surface(.glass(isEnabled ? tint.live : .clear), in: Circle()).frame(width: Self.side(size, scale), height: Self.side(size, scale))
    }
    /// The room the button takes: its circle at the text's scale, never less than a finger.
    static func side(_ size: Metrics.Dot, _ scale: CGFloat) -> CGFloat { max(size.circle * scale, Metrics.touch) }
    #endif
}

#if !os(macOS)
/// A round button on the iPhone dims while it is held; its glass answers the touch too, while motion is welcome.
private struct RoundPress: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View { configuration.label.opacity(configuration.isPressed ? Opacity.pressed : 1) }
}
#endif
