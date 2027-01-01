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
        /// On the recording sheet, from the leading edge.
        case sheet
        /// In the black bar, after the time. Where the bar is too narrow the words go whole, before the time does.
        case bar(time: String)
    }

    /// The most lines the words take on the iPhone and the iPad: the newest three.
    static let mostLines = 3

    private let words: String
    private let place: Place

    public init(_ words: String, in place: Place) {
        self.words = words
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
                spoken.font(Typeface.liveKeys).foregroundStyle(Palette.ink).lineLimit(Self.mostLines).multilineTextAlignment(.center)
            }
        case .sheet:
            spoken.font(Typeface.liveSheet).foregroundStyle(Palette.ink).lineLimit(Self.mostLines)
                .frame(maxWidth: .infinity, alignment: .leading)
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
        Text(verbatim: words).truncationMode(.head).accessibilityAddTraits(.updatesFrequently)
    }

    private func clock(_ time: String) -> some View {
        Text(verbatim: time).font(Typeface.barTime).foregroundStyle(Palette.Island.ink).lineLimit(1).fixedSize()
    }
}
