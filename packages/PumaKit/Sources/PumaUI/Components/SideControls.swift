import PumaCore
import SwiftUI

extension View {
    /// The pill eases into its new form when `value` changes.
    public func eases(with value: some Equatable) -> some View { animation(.easeOut(duration: Motion.appear), value: value) }
}

/// The black, outlined shape of everything at the side of the screen.
private struct SideFill: ViewModifier {
    let radius: CGFloat
    var isLit = false

    func body(content: Content) -> some View {
        // Circular: a continuous corner as round as its side is long leaves nicks in the line.
        let shape = RoundedRectangle(cornerRadius: radius, style: .circular)
        content.edgeShape(shape).background(isLit ? Palette.Island.line : Palette.Island.fill, in: shape)
            .overlay(shape.strokeBorder(isLit ? Palette.Island.lineLit : Palette.Island.line))
    }
}

/// The thin outline that waits for the pointer.
public struct SideMark: View {
    public init() {}

    public var body: some View {
        Color.clear.frame(width: Metrics.Side.rest.width, height: Metrics.Side.rest.height).background(Palette.Island.fill, in: .capsule)
            .overlay(Capsule().strokeBorder(Palette.Island.faint)).accessibilityLabel("Puma")
    }
}

/// A button of the pill, with its name beside it while the pointer is on it, and its key in bold after the name.
public struct SideButton: View {
    private let choice: SideChoice
    @Environment(\.showsAllTips) private var showsAll
    @State private var isPointed = false

    public init(_ symbol: String, _ name: LocalizedStringKey, key: String? = nil, height: CGFloat = Metrics.Side.width, act: @escaping () -> Void) {
        choice = SideChoice(symbol, name, key: key, height: height, act: act)
    }

    public var body: some View {
        SideKey(choice: choice, isLit: isPointed).onHover { isPointed = $0 }
            .background(alignment: .leading) { if isPointed || showsAll { SideName(choice.name).arrives(.behind) } }
    }
}

/// The round button itself.
struct SideKey: View {
    let choice: SideChoice
    let isLit: Bool

    var body: some View {
        Button(action: choice.act) {
            Image(systemName: choice.symbol).font(Typeface.symbol(Metrics.Side.glyph)).edgeIcon(choice.symbol).foregroundStyle(Palette.Island.ink).frame(width: Metrics.Side.width, height: choice.height)
                .modifier(SideFill(radius: Metrics.Side.radius, isLit: isLit)).contentShape(.rect(cornerRadius: Metrics.Side.radius))
        }
        .buttonStyle(.plain).accessibilityLabel(choice.name)
    }
}

/// The name beside a button, behind it so that it can come out from under it.
struct SideName: View {
    let name: Text

    init(_ name: Text) { self.name = name }

    var body: some View {
        HStack(spacing: Metrics.Side.gap) {
            Color.clear.frame(width: Metrics.Side.width)
            SideLabel(name)
        }
        .fixedSize().allowsHitTesting(false)
    }
}

/// The capsule while something is recorded: upright at the side of the Mac's screen, or lying down as the phone's black
/// bar over the tabs. Both are the same black, with the same line around it.
public struct SideCapsule<Content: View>: View {
    /// How it stands: upright and as tall as asked, or lying as a bar as wide as its room.
    public enum Stand: Equatable { case upright(height: CGFloat), lying }
    private let stand: Stand
    private let content: Content

    public init(height: CGFloat, @ViewBuilder content: () -> Content) { self.init(.upright(height: height), content: content) }

    public init(_ stand: Stand, @ViewBuilder content: () -> Content) {
        self.stand = stand
        self.content = content()
    }

    public var body: some View {
        switch stand {
        case .upright(let height):
            VStack(spacing: Space.s) { content }.padding(.vertical, Space.edge).frame(width: Metrics.Side.width, height: height)
                .modifier(SideFill(radius: Metrics.Side.radius))
        case .lying:
            HStack(spacing: Space.m) { content }.padding(.leading, Space.l).padding(.trailing, Space.edge)
                .frame(maxWidth: .infinity, minHeight: Metrics.Phone.pill).modifier(SideFill(radius: Metrics.Phone.pill / 2))
        }
    }
}

/// The black bar of the phone's recording, full width: the bars, the time and a name, and the round Stop with the Mac's
/// red square. At the foot of the recording sheet it says "Recording"; pulled down over the tabs it is named by its note,
/// and a tap anywhere else brings the sheet back. Where the bar is narrow the name goes whole before the time does.
public struct RecordingBar: View {
    private let name: String
    private let time: String
    private let levels: [Double]
    private let open: (() -> Void)?
    private let stop: () -> Void

    /// `open`: brings the sheet back; nil where the bar stands in the sheet.
    public init(name: String, time: String, levels: [Double], open: (() -> Void)?, stop: @escaping () -> Void) {
        self.name = name
        self.time = time
        self.levels = levels
        self.open = open
        self.stop = stop
    }

    /// The time counts up from `since`, each second: only the bar's words draw again.
    public init(name: String, since: Date, levels: [Double], open: (() -> Void)?, stop: @escaping () -> Void) {
        self.init(name: name, time: "", levels: levels, open: open, stop: stop)
        self.since = since
    }

    private var since: Date?

    public var body: some View {
        SideCapsule(.lying) {
            // In a narrow bar the bars give way first, from their end; the time stays whole.
            SoundBars(levels, look: .noting).frame(minWidth: 0, alignment: .leading).clipped().accessibilityHidden(true)
            if let open {
                words.frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityAddTraits(.isButton).accessibilityHint("Shows the recording").accessibilityAction { open() }
            } else {
                words.frame(maxWidth: .infinity, alignment: .leading)
            }
            IslandDot(.stop, size: Metrics.Phone.dot, act: stop)
        }
        .contentShape(.capsule).onTapGesture { open?() }.accessibilityElement(children: .contain)
        .accessibilityIdentifier(open == nil ? "Sheet bar" : "Black bar")
    }

    @ViewBuilder private var words: some View {
        if let since {
            TimelineView(.periodic(from: since, by: 1)) { now in
                spoken(max(0, now.date.timeIntervalSince(since)).clock)
            }
        } else {
            spoken(time)
        }
    }

    /// VoiceOver reads the note's name, then the time, which keeps changing.
    private func spoken(_ time: String) -> some View {
        LiveWords(name, in: .bar(time: time)).accessibilityElement(children: .ignore).accessibilityLabel(name).accessibilityValue(time)
    }
}

/// The green dot that says Puma is ready, on the Dictation page's black bar.
public struct ReadyDot: View {
    public init() {}

    public var body: some View { Circle().fill(Palette.hearing).frame(width: Space.s, height: Space.s).accessibilityHidden(true) }
}

/// The black bar that says Puma is ready in the background, where the Dictation page's round button stood: a green dot,
/// the words, the minutes left, and at its end the round ✕ that ends the ready time, the part the recording's bar stops
/// with. It covers nothing, and a press beside the ✕ does nothing.
public struct ReadyBar: View {
    private let until: ReadyEnd
    private let end: () -> Void

    /// `until`: the end of the ready time, or none, until the person ends it.
    public init(until: ReadyEnd, end: @escaping () -> Void) {
        self.until = until
        self.end = end
    }

    /// The minutes left at `date`, a started minute counted whole; nil with no end.
    static func minutes(until: ReadyEnd, at date: Date) -> Int? {
        guard case .at(let end) = until else { return nil }
        return max(1, Int((end.timeIntervalSince(date) / 60).rounded(.up)))
    }

    /// When the minutes left draw again: on the minutes counted back from the end, so the first date the timeline hands
    /// is the moment it shows, not the start of the clock's minute.
    static func schedule(until: Date) -> PeriodicTimelineSchedule { .periodic(from: until.addingTimeInterval(-Self.day), by: 60) }

    /// A whole number of minutes, longer than any ready time with an end.
    private static let day: TimeInterval = 86_400

    /// With no end there are no minutes to count, and nothing draws again.
    @ViewBuilder public var body: some View {
        if case .at(let end) = until {
            TimelineView(Self.schedule(until: end)) { context in bar(minutes: Self.minutes(until: until, at: context.date)) }
        } else {
            bar(minutes: nil)
        }
    }

    private func bar(minutes: Int?) -> some View {
        SideCapsule(.lying) {
            ReadyDot()
            // At the largest text sizes the words wrap rather than leave the bar.
            HStack(alignment: .firstTextBaseline, spacing: Space.xs) {
                Text("Puma is ready").textStyle(.body, .island)
                if let minutes { Text("· \(minutes) min").textStyle(.body, .islandSoft) }
            }
            .fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine).accessibilityValue(minutes.map { "\($0) minutes left" } ?? "")
            RoundButton(.symbol("xmark"), "End the ready time", tone: .dark, size: .key, act: end)
        }
        .frame(maxWidth: Metrics.Phone.pillWidth).accessibilityElement(children: .contain).accessibilityIdentifier("Ready bar")
    }
}

/// The black label beside the pill: a name, a hint, or the words as they are heard. Its words read left to right, and it
/// stands against the pill on either side.
public struct SideLabel<Words: View>: View {
    private let text: Words

    public init(_ text: LocalizedStringKey) where Words == Text { self.text = Text(text) }
    public init(_ text: Text) where Words == Text { self.text = text }
    /// The words as they are heard: `LiveWords`, in the label's own type.
    public init(words: String) where Words == LiveWords { text = LiveWords(words, in: .side) }

    public var body: some View {
        text.font(Typeface.body).foregroundStyle(Palette.Island.ink).padding(.horizontal, Space.l).padding(.vertical, Metrics.Side.labelInset)
            .frame(minHeight: Metrics.Side.label).modifier(SideFill(radius: Metrics.Side.label / 2)).environment(\.layoutDirection, .leftToRight)
            .frame(maxWidth: Metrics.Side.words, alignment: .leading).fixedSize(horizontal: false, vertical: true)
    }
}

/// A card at the side: a question, an offer, or what is being said.
public struct SideCard<Content: View>: View {
    private let size: CGSize
    private let content: Content

    public init(size: CGSize, @ViewBuilder content: () -> Content) {
        self.size = size
        self.content = content()
    }

    public var body: some View {
        content.frame(width: size.width, height: size.height).clipShape(.rect(cornerRadius: Metrics.pageRadius))
            .modifier(SideFill(radius: Metrics.pageRadius)).environment(\.layoutDirection, .leftToRight)
    }
}
