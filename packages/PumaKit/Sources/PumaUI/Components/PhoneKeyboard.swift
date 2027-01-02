import PumaCore
import SwiftUI

/// The Puma keyboard's ground: one height in every state, named for the tests that find it.
public struct KeyboardGround<Content: View>: View {
    private let content: Content

    public init(@ViewBuilder content: () -> Content) { self.content = content() }

    public var body: some View {
        VStack(spacing: Space.m) { content }
            .padding(.horizontal, Space.s).padding(.top, Space.m).padding(.bottom, Space.l)
            .frame(maxWidth: .infinity).frame(height: Metrics.Phone.keyboard, alignment: .bottom).background(Palette.side)
            .accessibilityElement(children: .contain).accessibilityIdentifier("Puma keyboard")
    }
}

/// A key that types into the field without Puma: globe, space, delete, return.
public struct TypingKey: View {
    private let name: String, symbol: String, isWide: Bool, act: () -> Void

    public init(_ name: String, symbol: String, isWide: Bool = false, act: @escaping () -> Void) {
        (self.name, self.symbol, self.isWide, self.act) = (name, symbol, isWide, act)
    }

    public var body: some View {
        Button(action: act) {
            Image(systemName: symbol).font(Typeface.symbol(19)).foregroundStyle(Palette.ink).edgeIcon(name)
                .frame(maxWidth: isWide ? .infinity : Metrics.Phone.keyWidth, minHeight: Metrics.Phone.key)
                .background(Palette.card, in: .rect(cornerRadius: Metrics.controlRadius))
                .overlay(RoundedRectangle(cornerRadius: Metrics.controlRadius).strokeBorder(Palette.edge))
        }
        .buttonStyle(.plain).accessibilityLabel(name)
    }
}

/// The keys in one row, as wide as a phone's keyboard at most.
public struct TypingKeys<Keys: View>: View {
    private let keys: Keys

    public init(@ViewBuilder keys: () -> Keys) { self.keys = keys() }

    public var body: some View { HStack(spacing: Space.s) { keys }.frame(maxWidth: Metrics.Phone.keys) }
}

/// The round black mic: the island's black, its line and its white glyph.
public struct RoundMic: View {
    private let act: () -> Void

    public init(act: @escaping () -> Void) { self.act = act }

    public var body: some View {
        Button(action: act) {
            Image(systemName: "mic.fill").font(Typeface.symbol(26, .semibold)).foregroundStyle(Palette.Island.ink).edgeIcon("Dictate")
                .frame(width: Metrics.Phone.mic, height: Metrics.Phone.mic)
                .background(Palette.Island.fill, in: .circle).overlay(Circle().strokeBorder(Palette.Island.line))
        }
        .buttonStyle(.plain).accessibilityLabel("Dictate")
    }
}

/// Until when Puma hears the keyboard without being opened.
public struct ReadyMark: View {
    private let until: ReadyEnd

    public init(until: ReadyEnd) { self.until = until }

    public var body: some View {
        HStack(spacing: Space.s) {
            ReadyDot()
            // Ready with no end, as after "Until I stop it" in Settings: no clock time to say.
            Text(Self.words(until)).font(Typeface.small).foregroundStyle(Palette.soft)
        }
    }

    /// What it says: the clock time the ready time ends at, or, with no end, only that Puma is ready.
    static func words(_ until: ReadyEnd) -> String {
        switch until {
        case .at(let end): "Ready until \(end.time)"
        case .noEnd: "Ready"
        }
    }
}

/// The green dot that says Puma is ready, on the keyboard and on the Dictation page's black bar.
public struct ReadyDot: View {
    public init() {}

    public var body: some View { Circle().fill(Palette.hearing).frame(width: Space.s, height: Space.s).accessibilityHidden(true) }
}

/// The words as they are heard, over the pill and as wide as it.
public struct WordsBubble: View {
    private let words: String

    public init(_ words: String) { self.words = words }

    public var body: some View {
        Text(verbatim: words).font(Typeface.body).foregroundStyle(Palette.Island.ink).lineLimit(3).truncationMode(.head)
            .padding(.horizontal, Space.l).padding(.vertical, Space.s).frame(maxWidth: .infinity, alignment: .leading)
            .background(Palette.Island.fill, in: .rect(cornerRadius: Metrics.Phone.pill / 2))
            .opacity(words.isEmpty ? 0 : 1).frame(height: Metrics.Phone.words, alignment: .bottom)
            .accessibilityElement(children: .combine).accessibilityIdentifier("Puma words")
    }
}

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
                Text(max(0, time.date.timeIntervalSince(since)).clock)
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
