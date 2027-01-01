import SwiftUI

/// The tints of the system's own glass, which `Surface.glass` draws: what it is tinted with, the colour of what stands
/// on it, and the solid ground shown in its place for someone who asked for less transparency.
public struct GlassTint: Sendable, Equatable {
    /// Nil: clear glass.
    let tint: Color?
    /// Glyphs and words on it.
    let ink: Color
    /// With Reduce Transparency on: the ground, and the line around it.
    let solid: Color
    let line: Color
    /// A control: the glass answers a touch by itself.
    let isLive: Bool

    /// Clear glass over the page: a round button that floats over a list, the ✕ on the keyboard.
    public static let clear = GlassTint(tint: nil, ink: Palette.ink, solid: Palette.card, line: Palette.edge, isLive: false)
    /// The one that matters: black on light, white on dark, as the microphone and the ✓ of the keyboard.
    public static let strong = GlassTint(tint: Palette.strong, ink: Palette.onStrong, solid: Palette.strong, line: .clear, isLive: false)
    /// Black in light and dark: the record button and the black bar over the tabs.
    public static let dark = GlassTint(tint: Palette.Island.fill, ink: Palette.Island.ink, solid: Palette.Island.fill, line: Palette.Island.line,
                                       isLive: false)

    /// The same glass on something that can be pressed.
    public var live: GlassTint { GlassTint(tint: tint, ink: ink, solid: solid, line: line, isLive: true) }
}

extension Metrics {
    /// A round button: how wide its circle is, and how large the glyph in it.
    public struct Dot: Sendable, Equatable {
        public let circle: CGFloat
        /// The glyph, and the mark drawn where there is none: the square of stop, the red dot of record.
        let glyph: CGFloat
        let weight: Font.Weight
        let mark: CGFloat

        /// Beside the camera on the Mac, and on the Dynamic Island.
        public static let island = Dot(circle: Metrics.Island.dot, glyph: 10, weight: .bold, mark: Metrics.Island.stop)
        /// On the pill at the side of the Mac's screen.
        public static let side = Dot(circle: Metrics.Side.dot, glyph: 10, weight: .bold, mark: Metrics.Island.stop)
        /// The cross of a card on the island, with the time left around it.
        public static let close = Dot(circle: Metrics.Island.close, glyph: 10, weight: .bold, mark: Metrics.Island.stop)
        /// On the keyboard's bar: the microphone, and the ✕ and ✓ while it listens; a phone held upright, on its side,
        /// and an iPad.
        public static let key = Dot(circle: 42, glyph: 17, weight: .semibold, mark: 14)
        public static let keyWide = Dot(circle: 34, glyph: 14, weight: .semibold, mark: 12)
        public static let keyPad = Dot(circle: 48, glyph: 19, weight: .semibold, mark: 16)
        /// The mark on the keyboard that opens Puma.
        public static let mark = Dot(circle: 34, glyph: 14, weight: .semibold, mark: 12)
        /// The record button that floats over the list: its mark is the red dot.
        public static let record = Dot(circle: 64, glyph: 24, weight: .semibold, mark: 22)
    }

    /// The least a finger can reliably press, on the iPhone and the iPad.
    public static let touch: CGFloat = 44
}
