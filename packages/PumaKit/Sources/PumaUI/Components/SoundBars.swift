import SwiftUI

/// Bars that move with the voice.
public struct SoundBars: View {
    public enum Look { case white, green }
    private struct Bar: Identifiable { let id: Int, level: Double }

    private let bars: [Bar]
    private let look: Look

    /// `levels`: 0 to 1, the newest last.
    public init(_ levels: some Sequence<Double>, look: Look) {
        bars = levels.enumerated().map { Bar(id: $0, level: $1) }
        self.look = look
    }

    public var body: some View {
        HStack(spacing: Space.xxs) {
            ForEach(bars) { bar in
                Capsule().fill(look == .green ? Palette.Island.voice : Palette.Island.ink)
                    .frame(width: Metrics.Island.bar, height: Metrics.Island.quietBar + bar.level * Metrics.Island.loudBar)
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
