import Foundation
import PumaCore
import Testing

/// A call as it comes in live: sentences on both sides in turn, some heard back through the loudspeaker, some cut by
/// a long pause and not by a full stop, and the last words of each side still unsure. Made the same every time.
private struct GrowingCall {
    private var state: UInt64 = 11
    private(set) var room: [Word] = []
    private(set) var call: [Word] = []
    private var at = 0.0

    private mutating func next(_ count: Int) -> Int {
        state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
        return Int(state >> 33) % count
    }

    /// One more sentence, and the words still unsure at the end of each side.
    mutating func grow() -> (room: [Word], call: [Word]) {
        let count = 3 + next(10), full = next(4) != 0, echo = next(6) == 0
        let sentence = (0..<count).map { index in
            Word(index == count - 1 && full ? "word\(next(50))." : "word\(next(50))", start: at + Double(index) * 0.4,
                 end: at + Double(index) * 0.4 + 0.3)
        }
        if next(2) == 0 {
            room += sentence
            if echo { call += sentence.map { $0.later(by: -0.2) } }
        } else {
            call += sentence
            if echo { room += sentence.map { $0.later(by: 0.2) } }
        }
        at += Double(count) * 0.4 + [0.1, 0.5, 2, 5][next(4)]
        let unsure = { (words: [Word]) in words.enumerated().map { $0.offset >= words.count - 2 ? $0.element.marked(unsure: true) : $0.element } }
        return (unsure(room), unsure(call))
    }
}

@Suite struct LiveTurnsTests {
    @Test func theLiveTurnsAreTheTurnsOfAllOfIt() {
        var call = GrowingCall(), live = LiveTurns()
        for _ in 0..<600 {
            let (room, them) = call.grow()
            #expect(live.turns(room: room, call: them) == Transcript.turns(room: room, call: them))
        }
    }

    @Test func aLongCallMakesAgainOnlyItsLastPart() {
        var call = GrowingCall(), live = LiveTurns()
        var words = 0
        for _ in 0..<3_000 {
            let (room, them) = call.grow()
            _ = live.turns(room: room, call: them)
            words = room.count + them.count
        }
        #expect(words > 15_000)
        #expect(live.madeAgain < 400, "the words it made into turns again, of \(words)")
    }

    @Test func wordsThatChangeFarBackAreMadeAgain() {
        var call = GrowingCall(), live = LiveTurns()
        var room: [Word] = [], them: [Word] = []
        for _ in 0..<400 { (room, them) = call.grow() }
        _ = live.turns(room: room, call: them)
        // As when a change of language is heard late: the words of the last minutes are read again.
        room = room.map { $0.start > room[room.count / 2].start ? Word("other", start: $0.start, end: $0.end) : $0 }
        #expect(live.turns(room: room, call: them) == Transcript.turns(room: room, call: them))
    }
}
