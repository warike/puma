import Foundation
import PumaCore
import Testing

/// Every move of the keyboard's dictation, allowed and refused (ADR 0005): each state meets each event once.
@Suite struct KeyboardDictationTests {
    typealias Dictation = KeyboardDictation
    static let now = Date(timeIntervalSinceReferenceDate: 800_000_000)
    static let later = now.addingTimeInterval(100), earlier = now.addingTimeInterval(-1), newer = now.addingTimeInterval(300)
    static let id = UUID(), other = UUID(), fresh = UUID()
    static let ask = Dictation.Ask(id: id, readyUntil: .at(later)), pastAsk = Dictation.Ask(id: id, readyUntil: .at(earlier))
    static let heard = Dictation.Heard(words: "Move the", levels: [0.4], microphone: "ACME Microphone")

    static let states: [String: Dictation] = [
        "idle ready": .idle(readyUntil: .at(later)), "idle past": .idle(readyUntil: .at(earlier)), "idle closed": .idle(readyUntil: nil),
        "getting ready": .gettingReady, "asked": .listening(ask, heard: nil), "heard": .listening(ask, heard: heard),
        "writing": .writing(ask, heard: Dictation.Heard(words: "Move the", levels: [], microphone: "ACME Microphone")),
        "inserted": .inserted(ask), "inserted past": .inserted(pastAsk), "failed": .failed(.noAnswer),
    ]

    static let events: [String: Dictation.Event] = [
        "tap": .tap(fresh), "finish": .finish, "cancel": .cancel, "hidden": .hidden,
        "no answer": .noAnswer(id), "no answer to another": .noAnswer(other),
        "ready": .answer(.ready(until: .at(newer))), "getting ready": .answer(.gettingReady),
        "words": .answer(.listening(id: id, levels: [0.8], words: "Move the design", microphone: "ACME Microphone")),
        "words of another": .answer(.listening(id: other, levels: [0.8], words: "Someone else")),
        "text": .answer(.text(id: id, "Move the design review.")), "text of another": .answer(.text(id: other, "Someone else's.")),
        "busy": .answer(.closed(.busy)),
    ]

    typealias Outcome = (Dictation, [Dictation.Effect])
    static let listened = Dictation.Heard(words: "Move the design", levels: [0.8], microphone: "ACME Microphone")
    static let started: Outcome = (.listening(Dictation.Ask(id: fresh, readyUntil: .at(later)), heard: nil), [.ask(.start, fresh), .wait(fresh)])
    static let opened: Outcome = (.idle(readyUntil: nil), [.open(.notReady)])
    static let inserted: Outcome = (.inserted(ask), [.stopWaiting, .insert("Move the design review.", id)])
    static let thrownAway: Outcome = (.idle(readyUntil: .at(later)), [.ask(.cancel, id), .stopWaiting])
    static let over: Outcome = (.idle(readyUntil: .at(newer)), [.stopWaiting])
    static let readyAgain: Outcome = (.idle(readyUntil: .at(newer)), [])
    static let closed: Outcome = (.idle(readyUntil: nil), [])

    /// Each allowed move: the state, the event, where it leads and what it asks for.
    static let allowed: [String: Outcome] = [
        "idle ready + tap": started, "inserted + tap": started,
        "idle past + tap": opened, "idle closed + tap": opened, "inserted past + tap": opened, "failed + tap": opened,
        // ✓ before the app took the start is refused: a finish would take the start's place, and the app ignores it.
        "heard + finish": (.writing(ask, heard: Dictation.Heard(words: "Move the", levels: [], microphone: "ACME Microphone")), [.ask(.finish, id)]),
        "asked + cancel": thrownAway, "heard + cancel": thrownAway, "asked + hidden": thrownAway, "heard + hidden": thrownAway,
        "writing + hidden": (.idle(readyUntil: .at(later)), [.ask(.finish, id), .stopWaiting]),
        "asked + no answer": (.failed(.noAnswer), [.ask(.cancel, id), .open(.noAnswer)]),
        "asked + words": (.listening(ask, heard: listened), [.heard, .stopWaiting]),
        "heard + words": (.listening(ask, heard: listened), []),
        "writing + words": (.writing(ask, heard: Dictation.Heard(words: "Move the design", levels: [], microphone: "ACME Microphone")), []),
        "asked + text": inserted, "heard + text": inserted, "writing + text": inserted,
        "asked + ready": (.listening(Dictation.Ask(id: id, readyUntil: .at(newer)), heard: nil), []),
        "heard + ready": over, "writing + ready": over,
        "asked + busy": (.failed(.closed(.busy)), [.stopWaiting]), "heard + busy": (.failed(.closed(.busy)), [.stopWaiting]),
        "writing + busy": (.failed(.closed(.busy)), [.stopWaiting]),
        "idle ready + ready": readyAgain, "idle past + ready": readyAgain, "idle closed + ready": readyAgain, "getting ready + ready": readyAgain,
        "inserted + ready": readyAgain, "inserted past + ready": readyAgain, "failed + ready": readyAgain,
        "idle ready + getting ready": (.gettingReady, []), "idle past + getting ready": (.gettingReady, []),
        "idle closed + getting ready": (.gettingReady, []), "inserted + getting ready": (.gettingReady, []),
        "inserted past + getting ready": (.gettingReady, []), "failed + getting ready": (.gettingReady, []),
        "idle ready + busy": closed, "idle past + busy": closed, "getting ready + busy": closed, "inserted + busy": closed, "inserted past + busy": closed,
    ]

    static let moves = states.keys.sorted().flatMap { state in events.keys.sorted().map { "\(state) + \($0)" } }

    private func take(_ move: String) -> Outcome {
        let parts = move.components(separatedBy: " + ")
        var dictation = Self.states[parts[0]]!
        let effects = dictation.take(Self.events[parts[1]]!, at: Self.now)
        return (dictation, effects)
    }

    @Test func everyAllowedMoveIsAMoveOfTheTable() {
        #expect(Set(Self.allowed.keys).isSubset(of: Set(Self.moves)))
    }

    @Test(arguments: KeyboardDictationTests.moves.filter { KeyboardDictationTests.allowed[$0] != nil }) func anAllowedMove(_ move: String) {
        let (dictation, effects) = take(move), wanted = Self.allowed[move]!
        #expect(dictation == wanted.0, "\(move)")
        #expect(effects == wanted.1, "\(move)")
    }

    @Test(arguments: KeyboardDictationTests.moves.filter { KeyboardDictationTests.allowed[$0] == nil }) func aRefusedMove(_ move: String) {
        let (dictation, effects) = take(move)
        #expect(dictation == Self.states[move.components(separatedBy: " + ")[0]]!, "\(move)")
        #expect(effects.isEmpty, "\(move)")
    }

    @Test func theOpenAskIsWhatEachBeatSaysAgain() {
        #expect(Self.states["asked"]!.open?.act == .start)
        #expect(Self.states["writing"]!.open?.act == .finish)
        #expect(Self.states["inserted"]!.open == nil && Self.states["inserted"]!.inserted == Self.id)
        #expect(Self.states.values.filter(\.isListening).count == 3)
    }
}
