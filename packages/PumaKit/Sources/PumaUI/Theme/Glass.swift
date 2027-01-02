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

    /// The grey glass of the letter keyboard, in the idle keyboard and while it listens.
    public static let keys = GlassTint(tint: Palette.Keys.ground, ink: Palette.ink, solid: Palette.Keys.ground, line: .clear, isLive: false)

    /// The same glass on something that can be pressed.
    public var live: GlassTint { GlassTint(tint: tint, ink: ink, solid: solid, line: line, isLive: true) }
}
