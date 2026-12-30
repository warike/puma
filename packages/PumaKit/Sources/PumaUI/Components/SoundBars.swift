import SwiftUI

/// Bars that move with the voice.
public struct SoundBars: View {
    /// White while dictating, green while the notetaker runs.
    public enum Look { case dictating, noting }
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
        let line = isStacked ? AnyLayout(VStackLayout(spacing: Space.xxs)) : AnyLayout(HStackLayout(spacing: Space.xxs))
        line {
            ForEach(bars) { bar in
                let long = Metrics.Island.quietBar + bar.level * Metrics.Island.loudBar, thin = Metrics.Island.bar
                Capsule().fill(look == .noting ? Palette.Island.voice : Palette.Island.ink).frame(width: isStacked ? long : thin, height: isStacked ? thin : long)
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

/// The app's mark: five bars.
public struct BrandMark: View {
    private struct Bar: Identifiable { let id: Int, height: CGFloat }
    private static let bars = [14, 8, 11, 6, 14].enumerated().map { Bar(id: $0, height: $1) }
    public init() {}

    public var body: some View {
        HStack(spacing: Space.xxs) { ForEach(Self.bars) { Capsule().fill(Palette.ink).frame(width: Space.xxs, height: $0.height) } }.accessibilityHidden(true)
    }
}
