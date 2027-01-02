import Foundation
import PumaCore
import Testing

/// Every move of the app's side of the keyboard's link, allowed and refused (ADR 0005): each state meets each event once.
@Suite struct LinkStateTests {
    static let now = Date(timeIntervalSinceReferenceDate: 800_000_000)
    static let soon = now.addingTimeInterval(60), far = now.addingTimeInterval(Link.ready + 60), woken = now.addingTimeInterval(Link.ready)
    static let id = UUID(), other = UUID()

    static let states: [String: LinkState] = [
        "closed": .closed, "ready soon": .ready(until: .at(soon)), "ready far": .ready(until: .at(far)),
        "asking": .asking(id, readyUntil: .at(soon)), "done": .done(id, readyUntil: .at(soon)),
    ]
    static let events: [String: LinkState.Event] = [
        "make ready": .makeReady(.fiveMinutes), "make ready until stopped": .makeReady(.untilStopped), "end ready": .endReady,
        "start": .start(id), "start another": .start(other), "settle": .settle(id, .fiveMinutes),
        "settle until stopped": .settle(id, .untilStopped), "settle another": .settle(other, .fiveMinutes),
    ]

    /// Each allowed move and where it leads: making Puma ready never shortens the ready time, for the time chosen in
    /// Settings; ending it ends it now, once; an ask starts once; only the open one ends, and Puma stays ready after it
    /// for the time chosen.
    static let allowed: [String: LinkState] = [
        "closed + make ready": .ready(until: .at(woken)), "ready soon + make ready": .ready(until: .at(woken)), "ready far + make ready": .ready(until: .at(far)),
        "asking + make ready": .asking(id, readyUntil: .at(woken)), "done + make ready": .done(id, readyUntil: .at(woken)),
        "closed + make ready until stopped": .ready(until: .noEnd), "ready soon + make ready until stopped": .ready(until: .noEnd),
        "ready far + make ready until stopped": .ready(until: .noEnd), "asking + make ready until stopped": .asking(id, readyUntil: .noEnd),
        "done + make ready until stopped": .done(id, readyUntil: .noEnd),
        "ready soon + end ready": .ready(until: .at(now)), "ready far + end ready": .ready(until: .at(now)),
        "asking + end ready": .asking(id, readyUntil: .at(now)), "done + end ready": .done(id, readyUntil: .at(now)),
        "closed + start": .asking(id, readyUntil: .at(.distantPast)), "closed + start another": .asking(other, readyUntil: .at(.distantPast)),
        "ready soon + start": .asking(id, readyUntil: .at(soon)), "ready soon + start another": .asking(other, readyUntil: .at(soon)),
        "ready far + start": .asking(id, readyUntil: .at(far)), "ready far + start another": .asking(other, readyUntil: .at(far)),
        "done + start another": .asking(other, readyUntil: .at(soon)),
        "asking + settle": .done(id, readyUntil: .at(woken)), "asking + settle until stopped": .done(id, readyUntil: .noEnd),
    ]

    static let moves = states.keys.sorted().flatMap { state in events.keys.sorted().map { "\(state) + \($0)" } }

    private func after(_ move: String) -> LinkState? {
        let parts = move.components(separatedBy: " + ")
        return Self.states[parts[0]]!.after(Self.events[parts[1]]!, at: Self.now)
    }

    @Test func everyAllowedMoveIsAMoveOfTheTable() {
        #expect(Set(Self.allowed.keys).isSubset(of: Set(Self.moves)))
    }

    @Test(arguments: LinkStateTests.moves.filter { LinkStateTests.allowed[$0] != nil }) func anAllowedMove(_ move: String) {
        #expect(after(move) == Self.allowed[move], "\(move)")
    }

    @Test(arguments: LinkStateTests.moves.filter { LinkStateTests.allowed[$0] == nil }) func aRefusedMove(_ move: String) {
        #expect(after(move) == nil, "\(move)")
    }

    @Test func theReadyTimeAndTheOpenAskAreReadFromTheState() {
        #expect(LinkState.closed.readyUntil == .at(.distantPast))
        #expect(Self.states["done"]!.readyUntil == .at(Self.soon))
        #expect(Self.states["asking"]!.asking == Self.id && Self.states["done"]!.asking == nil)
    }
}
