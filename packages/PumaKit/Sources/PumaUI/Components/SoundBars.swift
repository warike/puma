import SwiftUI

/// Bars that move with the voice.
public struct SoundBars: View {
    /// White while dictating, green while the notetaker runs: in the black of the island and the pill. On the keyboard of
    /// the iPhone and the iPad, the middle of what it shows: larger, in the ink of the page, white on dark.
    public enum Look {
        case dictating, noting, keys

        var fill: Color {
            switch self {
            case .dictating: Palette.Island.ink
            case .noting: Palette.Island.voice
            case .keys: Palette.ink
            }
        }

        /// How thick a bar is, how long when silent, how much longer at the loudest, and the room between two.
        var thin: CGFloat { self == .keys ? Metrics.Keys.soundBar : Metrics.Island.bar }
        var quiet: CGFloat { self == .keys ? Metrics.Keys.quietBar : Metrics.Island.quietBar }
        var loud: CGFloat { self == .keys ? Metrics.Keys.loudBar : Metrics.Island.loudBar }
        var gap: CGFloat { self == .keys ? Space.xs : Space.xxs }
    }
    private struct Bar: Identifiable { let id: Int, level: Double }

    private let bars: [Bar]
    private let look: Look
    private let isStacked: Bool

    /// `levels`: 0 to 1, the newest last. `isStacked`: one under the other.
    public init(_ levels: some Sequence<Double>, look: Look, isStacked: Bool = false) {
        self.isStacked = isStacked
        bars = levels.enumerated().map { Bar(id: $0, level: $1) }
        self.look = look
    }

    public var body: some View {
        let line = isStacked ? AnyLayout(VStackLayout(spacing: look.gap)) : AnyLayout(HStackLayout(spacing: look.gap))
        line {
            ForEach(bars) { bar in
                let long = look.quiet + bar.level * look.loud
                Capsule().fill(look.fill).frame(width: isStacked ? long : look.thin, height: isStacked ? look.thin : long)
            }
        }
        .accessibilityHidden(true)
    }
}

/// Three small bars beside "Transcript" while it listens; they stand up while there is a voice.
public struct ListeningMark: View {
    private let hears: Bool
    public init(hears: Bool) { self.hears = hears }

    public var body: some View {
        HStack(spacing: Space.xxs) {
            bar(Space.s)
            bar(Space.m)
            bar(Space.s)
        }
        .accessibilityHidden(true)
    }

    private func bar(_ height: CGFloat) -> some View {
        Capsule().fill(Palette.hearing).frame(width: Metrics.Island.bar, height: hears ? height : Space.xs)
    }
}
