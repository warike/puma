import Foundation

/// The turns of a meeting while it records, made again every few tenths of a second. Only what came after the last
/// settled place is made again, so a rebuild costs the same at two hours as at two minutes; the turns are always
/// those of `Transcript.turns` over all of it. A place is settled a minute behind the newest words, between two
/// sentences of different sides that nothing later can join, and stays only while the words before it stay the same.
public struct LiveTurns {
    private typealias Sentence = Transcript.Sentence

    private var settled: [Turn] = []
    /// The words the settled turns were made of, of each side.
    private var room: [Word] = []
    private var call: [Word] = []
    private var theirs = false
    /// The last settled sentence, which the next must not join; and of each side, which a word less than four seconds
    /// after it would.
    private var last: Sentence?
    private var lastOf: [Side: Sentence] = [:]
    /// Where the latest settled sentence of the microphone ends: a word of the call near it would make it an echo.
    private var roomEnd = -Double.infinity

    /// How many words the last rebuild made into turns again.
    public private(set) var madeAgain = 0

    private static let behind = 60.0

    public init() {}

    public mutating func turns(room: [Word], call: [Word]) -> [Turn] {
        let theirs = Transcript.hasTheirs(call)
        var tail = stands(room, call, theirs) ? rest(room, call) : nil
        if tail.map({ !fits($0, room, call) }) ?? true {
            self = LiveTurns()
            tail = rest(room, call)
        }
        self.theirs = theirs
        let sentences = tail ?? []
        madeAgain = room.count - self.room.count + call.count - self.call.count
        let turns = Transcript.join(settled, Transcript.turns(of: sentences, theirs: theirs))
        settle(sentences, room, call)
        return turns
    }

    private func rest(_ room: [Word], _ call: [Word]) -> [Sentence] {
        Transcript.ordered(room[self.room.count...], call[self.call.count...], echoes: call)
    }

    /// The words the settled turns were made of are still there, as they were.
    private func stands(_ room: [Word], _ call: [Word], _ theirs: Bool) -> Bool {
        theirs == self.theirs && room.count >= self.room.count && call.count >= self.call.count
            && room[..<self.room.count].elementsEqual(self.room) && call[..<self.call.count].elementsEqual(self.call)
    }

    /// What came after can be made apart from what was settled, and joined to it.
    private func fits(_ tail: [Sentence], _ room: [Word], _ call: [Word]) -> Bool {
        guard let last else { return true }
        if let first = tail.first, first.start <= last.start { return false }
        if let first = tail.first(where: { !$0.isEcho }), first.side == last.side { return false }
        for (side, words, from) in [(Side.room, room, self.room.count), (.call, call, self.call.count)] {
            guard let before = lastOf[side], !before.isClosed, let next = words[from...].first(where: { !$0.isBreak }) else { continue }
            if next.start - before.end <= 4 { return false }
        }
        let next = call[self.call.count...].first { !$0.isBreak }
        return next.map { $0.start >= roomEnd + 1.5 } ?? true
    }

    /// Settles the latest place that can be: what is before it is never made again while it stands.
    private mutating func settle(_ tail: [Sentence], _ room: [Word], _ call: [Word]) {
        let newest = max(room.last?.end ?? 0, call.last?.end ?? 0)
        let lastRoom = tail.lastIndex { $0.side == .room } ?? -1, lastCall = tail.lastIndex { $0.side == .call } ?? -1
        // Where the call speaks next, from each sentence on.
        var nextCall = [Double?](repeating: nil, count: tail.count + 1)
        for index in tail.indices.reversed() { nextCall[index] = tail[index].side == .call ? tail[index].start : nextCall[index + 1] }
        var cut: Int?, end = roomEnd, open: [Side: Sentence] = lastOf
        for index in tail.indices.dropFirst() {
            let before = tail[index - 1], next = tail[index]
            if before.side == .room { end = max(end, before.end) }
            open[before.side] = before
            guard next.start < newest - Self.behind else { break }
            guard !before.isEcho, !next.isEcho, before.side != next.side, !before.words.contains(where: \.isUnsure) else { continue }
            // Each side's last sentence before it is closed for good: by its end, or by a sentence of its own after it.
            let closed = open.values.allSatisfy { $0.isClosed || index <= ($0.side == .room ? lastRoom : lastCall) }
            if closed, nextCall[index].map({ $0 >= end + 1.5 }) ?? true { cut = index }
        }
        guard let cut else { return }
        let part = tail[..<cut]
        settled = Transcript.join(settled, Transcript.turns(of: part, theirs: theirs))
        for side in Side.allCases {
            guard let sentence = part.last(where: { $0.side == side }) else { continue }
            lastOf[side] = sentence
            if side == .room {
                self.room += room[self.room.count..<sentence.next]
                roomEnd = max(roomEnd, part.filter { $0.side == .room }.map(\.end).max() ?? roomEnd)
            } else {
                self.call += call[self.call.count..<sentence.next]
            }
        }
        last = part.last
    }
}
