import SwiftUI

/// The pill while Puma records: ✕ when it can be thrown away, the bars, the time since `since`, and ✓ or stop.
public struct RecordingPill: View {
    private let levels: [Double], look: SoundBars.Look, since: Date
    private let cancel: (() -> Void)?, end: () -> Void

    public init(levels: [Double], look: SoundBars.Look, since: Date, cancel: (() -> Void)? = nil, end: @escaping () -> Void) {
        (self.levels, self.look, self.since, self.cancel, self.end) = (levels, look, since, cancel, end)
    }

    public var body: some View {
        HStack(spacing: Space.m) {
            if let cancel { IslandDot(.cancel, size: Metrics.Phone.dot, act: cancel) }
            SoundBars(levels.suffix(14), look: look).frame(width: Metrics.Phone.bars)
            TimelineView(.periodic(from: since, by: 1)) { time in
                Text(Duration.seconds(max(0, time.date.timeIntervalSince(since))).formatted(.time(pattern: .minuteSecond)))
                    .font(Typeface.bodyStrong).monospacedDigit().foregroundStyle(Palette.Island.ink)
            }
            IslandDot(look == .dictating ? .finish : .stop, size: Metrics.Phone.dot, act: end)
        }
        .padding(.horizontal, Space.s).frame(maxWidth: .infinity).frame(height: Metrics.Phone.pill)
        .background(Palette.Island.fill, in: .capsule).overlay(Capsule().strokeBorder(Palette.Island.line))
        .accessibilityElement(children: .contain).accessibilityIdentifier("Puma pill")
    }
}

/// The words and the pill, one over the other, with the same two edges.
public struct PillStack<Content: View>: View {
    private let content: Content

    public init(@ViewBuilder content: () -> Content) { self.content = content() }

    public var body: some View { VStack(spacing: Space.s) { content }.frame(maxWidth: Metrics.Phone.pillWidth) }
}
