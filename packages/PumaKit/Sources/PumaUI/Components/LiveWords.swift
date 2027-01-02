import PumaCore
import SwiftUI

/// The words as they are heard, wherever they show. They are always the newest: when they run out of room the oldest
/// go, never the last words said. VoiceOver reads them as a text that keeps changing.
public struct LiveWords: View {
    /// Where the words stand.
    public enum Place: Equatable {
        /// In the black label beside the Mac's pill: in the label's own type, as many lines as it lets them have.
        case side
        /// On the keyboard of the iPhone and the iPad while it listens, in the middle; "Listening…" until there are words.
        case keys
        /// On the recording sheet, from the leading edge, larger; "Listening…" until there are words.
        case sheet
        /// In the black bar, after the time. Where the bar is too narrow the words go whole, before the time does.
        case bar(time: String)
    }

    /// The most lines the words take on the iPhone and the iPad: the newest three.
    static let mostLines = 3
    /// The most of the words it is handed: more than any three lines or one bar can show.
    static let mostCharacters = 400

    private let words: String
    private let place: Place

    public init(_ words: String, in place: Place) {
        self.words = Word.newest(words, most: Self.mostCharacters)
        self.place = place
    }

    public var body: some View {
        switch place {
        case .side:
            spoken
        case .keys:
            if words.isEmpty {
                Text("Listening…").font(Typeface.liveKeys).foregroundStyle(Palette.soft)
            } else {
                newest(.center).font(Typeface.liveKeys).foregroundStyle(Palette.ink)
            }
        case .sheet:
            if words.isEmpty {
                Text("Listening…").font(Typeface.liveSheet).foregroundStyle(Palette.soft).frame(maxWidth: .infinity, alignment: .leading)
            } else {
                newest(.leading).font(Typeface.liveSheet).foregroundStyle(Palette.ink)
            }
        case .bar(let time):
            // The words never end in "…": they show whole beside the time, or not at all.
            ViewThatFits(in: .horizontal) {
                HStack(spacing: Space.m) {
                    clock(time)
                    spoken.font(Typeface.bar).foregroundStyle(Palette.Island.soft).lineLimit(1).fixedSize()
                }
                clock(time)
            }
            .accessibilityElement(children: .combine)
        }
    }

    private var spoken: some View {
        Text(verbatim: words).accessibilityAddTraits(.updatesFrequently)
    }

    /// The newest whole lines that fit, three at most: the words run on at the bottom and the oldest go out at the top.
    private func newest(_ alignment: TextAlignment) -> some View {
        NewestLines(most: Self.mostLines) {
            Text(verbatim: "A").hidden().accessibilityHidden(true)
            Text(verbatim: words).multilineTextAlignment(alignment)
                .frame(maxWidth: .infinity, alignment: alignment == .center ? .center : .leading)
                .accessibilityAddTraits(.updatesFrequently)
        }
        .clipped()
        // Offered its room before the space around it, so it shows its three lines where there is room for them.
        .layoutPriority(1)
    }

    private func clock(_ time: String) -> some View {
        Text(verbatim: time).font(Typeface.barTime).foregroundStyle(Palette.Island.ink).lineLimit(1).fixedSize()
    }
}

/// Shows the end of a text that is taller than its room: as many whole lines as fit, at most `most`, with the last line
/// at the bottom. Its first view is one line of the same type, which it only measures; its second is the text.
struct NewestLines: Layout {
    let most: Int

    /// How tall it stands: the whole text, or the whole lines that fit in `room`, at most `most`, and at least one.
    static func height(text: CGFloat, line: CGFloat, room: CGFloat?, most: Int) -> CGFloat {
        guard line > 0 else { return text }
        let lines = min(Double(most), max(1, (room.map { $0 / line } ?? .infinity).rounded(.down)))
        return min(text, lines * line)
    }

    /// Where the text starts: its bottom on the bottom of the room, so what does not fit is the oldest, at the top.
    static func top(text: CGFloat, in room: CGRect) -> CGFloat { room.maxY - text }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let probe = subviews.first, let text = subviews.last, subviews.count == 2 else { return .zero }
        let line = probe.sizeThatFits(.unspecified).height
        let whole = text.sizeThatFits(ProposedViewSize(width: proposal.width, height: nil))
        return CGSize(width: proposal.width ?? whole.width, height: Self.height(text: whole.height, line: line, room: proposal.height, most: most))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard let probe = subviews.first, let text = subviews.last, subviews.count == 2 else { return }
        probe.place(at: bounds.origin, proposal: .unspecified)
        let whole = text.sizeThatFits(ProposedViewSize(width: bounds.width, height: nil))
        // What does not fit goes out at the top, and `clipped` hides it.
        text.place(at: CGPoint(x: bounds.minX, y: Self.top(text: whole.height, in: bounds)), proposal: ProposedViewSize(width: bounds.width, height: whole.height))
    }
}
