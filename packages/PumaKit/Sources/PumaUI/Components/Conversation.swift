import PumaCore
import SwiftUI

/// Who said what, as bubbles, the newest in view. A bubble is the lazy unit, so a long note lays out only the lines in
/// view, and a new word lays out again only the line it lands in.
public struct Conversation: View {
    private static let end = -1

    private let lines: [Transcript.Line]
    private let voices: Voices
    private let search: String
    private let hit: Int?
    private let offersWayDown: Bool
    @State private var isAway = false

    /// `hit`: the turn to bring into view. `offersWayDown`: shows a button while the newest is out of view.
    public init(_ turns: [Turn], voices: Voices = Voices(), search: String = "", hit: Int? = nil, offersWayDown: Bool = false) {
        lines = Transcript.lines(turns)
        self.voices = voices
        self.search = search
        self.hit = hit
        self.offersWayDown = offersWayDown
    }

    public var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    ForEach(lines) { line in
                        LineBubble(line: line, voices: voices, search: search).equatable().padding(.top, room(above: line))
                    }
                    Color.clear.frame(height: Metrics.hairline).id(Self.end).padding(.top, lines.isEmpty ? 0 : Space.l)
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
                let first = Transcript.Line.Place(turn: hit, line: 0)
                proxy.scrollTo(first, anchor: .center)
                // Lines it had not drawn yet had only a guessed height: once they are there, aim again.
                try? await Task.sleep(for: .milliseconds(80))
                proxy.scrollTo(first, anchor: .center)
            }
        }
    }

    /// Turns stand apart, the lines of one turn close together.
    private func room(above line: Transcript.Line) -> CGFloat {
        if line.id == lines.first?.id { return 0 }
        return line.startsTurn ? Space.l : Space.xxs
    }
}

/// One line, with the speaker's name over the first of a turn. Equal lines are not laid out again.
private struct LineBubble: View, Equatable {
    let line: Transcript.Line
    let voices: Voices
    let search: String
    #if DEBUG
    @Environment(\.linesBuilt) private var built
    #endif

    private var isMine: Bool { voices.isYou(line.who) }

    var body: some View {
        #if DEBUG
        let _ = built?.count(line)
        #endif
        VStack(alignment: .leading, spacing: Space.xxs) {
            if line.startsTurn, !line.who.isEmpty {
                Text(voices.shown(line.who)).font(Typeface.rowStrong).foregroundStyle(voices.color(line.who)).padding(.leading, Space.xs).padding(.bottom, Space.xs)
            }
            Text(marked).textStyle(.row).textSelection(.enabled).padding(.horizontal, Space.m).padding(.vertical, Space.s)
                .background(isMine ? Palette.myBubble : Palette.theirBubble, in: UnevenRoundedRectangle(
                    topLeadingRadius: Metrics.bubbleTail, bottomLeadingRadius: isMine ? Metrics.cardRadius : Metrics.bubbleTail,
                    bottomTrailingRadius: Metrics.cardRadius, topTrailingRadius: Metrics.cardRadius))
        }
    }

    /// The words that may still change are grey; what is searched for is marked.
    private var marked: AttributedString {
        var out = AttributedString(line.text)
        if line.unsure > 0 { out[out.index(out.endIndex, offsetByCharacters: -line.unsure)...].foregroundColor = Palette.soft }
        var from = out.startIndex
        while !search.isEmpty, let found = out[from...].range(of: search, options: .caseInsensitive) {
            out[found].backgroundColor = Palette.marker
            from = found.upperBound
        }
        return out
    }

    static func == (one: Self, other: Self) -> Bool { one.line == other.line && one.voices == other.voices && one.search == other.search }
}

#if DEBUG
/// What the tests count: each line whose bubble was laid out, and its characters.
@MainActor final class LinesBuilt {
    private(set) var lines: [Transcript.Line.Place] = []
    private(set) var characters = 0

    func count(_ line: Transcript.Line) {
        lines.append(line.id)
        characters += line.text.count
    }

    func reset() {
        lines = []
        characters = 0
    }
}

// A key by hand, not `@Entry`: its macro comes with Xcode only, and the app also builds with the Command Line Tools.
private struct LinesBuiltKey: EnvironmentKey {
    static let defaultValue: LinesBuilt? = nil
}

extension EnvironmentValues {
    var linesBuilt: LinesBuilt? {
        get { self[LinesBuiltKey.self] }
        set { self[LinesBuiltKey.self] = newValue }
    }
}
#endif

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
