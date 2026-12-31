import PumaCore
import SwiftUI

/// Who said what, as bubbles, the newest in view.
public struct Conversation: View {
    private struct Row: Identifiable { let id: Int, turn: Turn }
    private static let end = -1

    private let rows: [Row]
    private let voices: Voices
    private let search: String
    private let hit: Int?
    private let offersWayDown: Bool
    @State private var isAway = false

    /// `hit`: the turn to bring into view. `offersWayDown`: shows a button while the newest is out of view.
    public init(_ turns: [Turn], voices: Voices = Voices(), search: String = "", hit: Int? = nil, offersWayDown: Bool = false) {
        rows = turns.enumerated().map { Row(id: $0, turn: $1) }
        self.voices = voices
        self.search = search
        self.hit = hit
        self.offersWayDown = offersWayDown
    }

    public var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: Space.l) {
                    ForEach(rows) { TurnBubbles(turn: $0.turn, voices: voices, search: search) }
                    Color.clear.frame(height: Metrics.hairline).id(Self.end)
                }
                .padding(.trailing, Space.xxl).padding(.vertical, Metrics.fade)
            }
            .defaultScrollAnchor(.bottom)
            .defaultScrollAnchor(.top, for: .alignment)  // a short talk starts at the top
            .onScrollGeometryChange(for: Bool.self) { $0.contentSize.height - $0.visibleRect.maxY > Metrics.awayFromEnd } action: { isAway = $1 }
            .fadingEdges([.top, .bottom])
            .overlay(alignment: .bottomTrailing) {
                if offersWayDown, isAway {
                    RoundButton("arrow.down", "Jump to bottom") { withAnimation { proxy.scrollTo(Self.end, anchor: .bottom) } }.padding(.bottom, Space.l).arrives(.veil)
                }
            }
            .task(id: hit) {
                guard let hit else { return }
                proxy.scrollTo(hit, anchor: .center)
                // Rows it had not drawn yet had only a guessed height: once they are there, aim again.
                try? await Task.sleep(for: .milliseconds(80))
                proxy.scrollTo(hit, anchor: .center)
            }
        }
    }
}

private struct TurnBubbles: View {
    private struct Sentence: Identifiable { let id: Int, text: String, unsure: Int }

    let turn: Turn
    let voices: Voices
    let search: String

    private var sentences: [Sentence] { turn.sentences.enumerated().map { Sentence(id: $0, text: $1, unsure: turn.unsure(at: $0)) } }
    private var isMine: Bool { voices.isYou(turn.who) }

    var body: some View {
        VStack(alignment: .leading, spacing: Space.xxs) {
            if !turn.who.isEmpty {
                Text(voices.shown(turn.who)).font(Typeface.rowStrong).foregroundStyle(voices.color(turn.who)).padding(.leading, Space.xs).padding(.bottom, Space.xs)
            }
            ForEach(sentences) { sentence in
                Text(marked(sentence)).textStyle(.row).textSelection(.enabled).padding(.horizontal, Space.m).padding(.vertical, Space.s)
                    .background(isMine ? Palette.myBubble : Palette.theirBubble, in: UnevenRoundedRectangle(
                        topLeadingRadius: Metrics.bubbleTail, bottomLeadingRadius: isMine ? Metrics.cardRadius : Metrics.bubbleTail,
                        bottomTrailingRadius: Metrics.cardRadius, topTrailingRadius: Metrics.cardRadius))
            }
        }
    }

    /// The words that may still change are grey; what is searched for is marked.
    private func marked(_ sentence: Sentence) -> AttributedString {
        var out = AttributedString(sentence.text)
        if sentence.unsure > 0 { out[out.index(out.endIndex, offsetByCharacters: -sentence.unsure)...].foregroundColor = Palette.soft }
        var from = out.startIndex
        while !search.isEmpty, let found = out[from...].range(of: search, options: .caseInsensitive) {
            out[found].backgroundColor = Palette.marker
            from = found.upperBound
        }
        return out
    }
}

extension Voices {
    /// A speaker keeps one colour, also once there is a name.
    func color(_ who: String) -> Color {
        if isYou(who) { return Palette.mine }
        if let number = Voices.number(who) { return Palette.speakers[(number - 1) % Palette.speakers.count] }
        return names[who] == nil ? Palette.ink : Palette.speakers[2]
    }
}

/// The dot in a speaker's colour.
public struct VoiceDot: View {
    private let who: String
    public init(_ who: String) { self.who = who }

    public var body: some View { Circle().fill(Voices().color(who)).frame(width: Metrics.dot, height: Metrics.dot).accessibilityHidden(true) }
}

extension View {
    /// Lines fade out where the scroll goes on.
    public func fadingEdges(_ edges: Edge.Set) -> some View {
        mask(VStack(spacing: 0) {
            LinearGradient(colors: [edges.contains(.top) ? .clear : .black, .black], startPoint: .top, endPoint: .bottom).frame(height: Metrics.fade)
            Color.black
            LinearGradient(colors: [.black, edges.contains(.bottom) ? .clear : .black], startPoint: .top, endPoint: .bottom).frame(height: Metrics.fade)
        })
    }
}
