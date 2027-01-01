import Foundation
import PumaCore
import Testing

/// Every move of the app's side of the keyboard's link, allowed and refused (ADR 0005): each state meets each event once.
@Suite struct LinkStateTests {
    static let now = Date(timeIntervalSinceReferenceDate: 800_000_000)
    static let soon = now.addingTimeInterval(60), far = now.addingTimeInterval(Link.ready + 60), woken = now.addingTimeInterval(Link.ready)
    static let id = UUID(), other = UUID()

    static let states: [String: LinkState] = [
        "closed": .closed, "ready soon": .ready(until: soon), "ready far": .ready(until: far),
        "asking": .asking(id, readyUntil: soon), "done": .done(id, readyUntil: soon),
    ]
    static let events: [String: LinkState.Event] = [
        "wake": .wake, "start": .start(id), "start another": .start(other), "settle": .settle(id), "settle another": .settle(other),
    ]

    /// Each allowed move and where it leads: a wake never shortens the ready time; an ask starts once; only the open one ends.
    static let allowed: [String: LinkState] = [
        "closed + wake": .ready(until: woken), "ready soon + wake": .ready(until: woken), "ready far + wake": .ready(until: far),
        "asking + wake": .asking(id, readyUntil: woken), "done + wake": .done(id, readyUntil: woken),
        "closed + start": .asking(id, readyUntil: .distantPast), "closed + start another": .asking(other, readyUntil: .distantPast),
        "ready soon + start": .asking(id, readyUntil: soon), "ready soon + start another": .asking(other, readyUntil: soon),
        "ready far + start": .asking(id, readyUntil: far), "ready far + start another": .asking(other, readyUntil: far),
        "done + start another": .asking(other, readyUntil: soon),
        "asking + settle": .done(id, readyUntil: woken),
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
        #expect(LinkState.closed.readyUntil == .distantPast)
        #expect(Self.states["done"]!.readyUntil == Self.soon)
        #expect(Self.states["asking"]!.asking == Self.id && Self.states["done"]!.asking == nil)
    }
}
