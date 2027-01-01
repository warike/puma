import Foundation
import PumaCore
import Testing

/// ADR 0005: what the keyboard shows from the app's file, and when the app counts its keyboard as gone.
@Suite struct KeyboardLinkTests {
    private let now = Date(timeIntervalSinceReferenceDate: 800_000_000)
    private let id = UUID()

    @Test func aLiveAnswerIsShownAsItIs() {
        let line = AppLine(answer: .listening(id: id, levels: [0.4], words: "Move the"), beat: now.addingTimeInterval(-1))
        #expect(line.shown(at: now) == .listening(id: id, levels: [0.4], words: "Move the"))
    }

    @Test func anAppWhoseBeatStoppedIsClosed() {
        let line = AppLine(answer: .ready(until: now.addingTimeInterval(200)), beat: now.addingTimeInterval(-6))
        #expect(line.shown(at: now) == .closed(.notOpen))
    }

    @Test func aBeatFromTheFutureCountsAsStale() {
        let line = AppLine(answer: .ready(until: now.addingTimeInterval(200)), beat: now.addingTimeInterval(60))
        #expect(line.shown(at: now) == .closed(.notOpen))
    }

    @Test func readyEndsAtItsTime() {
        let line = AppLine(answer: .ready(until: now.addingTimeInterval(-1)), beat: now)
        #expect(line.shown(at: now) == .closed(.timedOut))
    }

    @Test func aKeyboardCountsWhileItShowsAndBeats() {
        let ask = KeyboardAsk(id: id, act: .start, isShowing: true, beat: now.addingTimeInterval(-2))
        #expect(ask.isHere(at: now))
        #expect(!KeyboardAsk(id: id, act: .start, isShowing: false, beat: now).isHere(at: now))
        #expect(!KeyboardAsk(id: id, act: .start, isShowing: true, beat: now.addingTimeInterval(-6)).isHere(at: now))
    }

    @Test func bothSidesReadWhatTheOtherWrote() throws {
        let ask = KeyboardAsk(id: id, act: .finish, isShowing: true, beat: now, inserted: id)
        #expect(try JSONDecoder().decode(KeyboardAsk.self, from: JSONEncoder().encode(ask)) == ask)
        let line = AppLine(answer: .text(id: id, "Move the design review."), beat: now)
        #expect(try JSONDecoder().decode(AppLine.self, from: JSONEncoder().encode(line)) == line)
    }
}
