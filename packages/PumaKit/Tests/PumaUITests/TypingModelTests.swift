import Foundation
import Observation
import PumaCore
import PumaMocks
import Synchronization
@testable import PumaUI
import Testing

/// The keys that type without Puma: each touch reaches the field as the system's keyboard does, and the keys follow it.
@MainActor @Suite struct TypingModelTests {
    /// A field played by hand: what is before the cursor, changed by each edit.
    private final class HandField {
        var text = ""
        var edits: [Typing.Edit] = []

        func take(_ edit: Typing.Edit) {
            edits.append(edit)
            switch edit {
            case .insert(let added): text += added
            case .delete(let count): text = String(text.dropLast(count))
            case .move, .nextKeyboard: break
            }
        }
    }

    private func model(_ field: HandField, time: Time = .system) -> TypingModel {
        let typing = TypingModel(time: time)
        typing.before = { field.text }
        typing.onEdit = { field.take($0) }
        typing.enter(Field())
        return typing
    }

    @Test func lettersGoInAndTheFirstIsACapital() {
        let field = HandField(), typing = model(field)
        #expect(typing.plane == .capitals)
        for key: Key in [.text("L"), .text("u"), .space] { typing.take(.press(key)) }
        #expect(field.text == "Lu ")
        #expect(typing.plane == .small)
    }

    @Test func aHeldDeleteReachesTheFieldAndAMovedCursorToo() {
        let field = HandField(), typing = model(field)
        field.text = "Move the design"
        typing.take(.delete(repeats: 0))
        typing.take(.delete(repeats: Typing.wordsAfter))
        #expect(field.text == "Move the ")
        typing.take(.move(-3))
        #expect(field.edits.last == .move(-3))
    }

    @Test func anAccentIsTypedAndAClickIsAsked() {
        let field = HandField(), typing = model(field)
        var clicks = 0
        typing.onClick = { clicks += 1 }
        typing.take(.click)
        typing.take(.type("É"))
        #expect(field.text == "É" && clicks == 1)
    }

    /// Another field opens on its own keys; in the same one, only the capitals follow the text.
    @Test func anotherFieldOpensOnItsOwnKeys() {
        let field = HandField(), typing = model(field)
        typing.read(Field(kind: .email, returnKey: .go))
        #expect(typing.field.kind == .email)
        #expect(typing.lines(showsGlobe: false).last?.keys.map(\.key).contains(.text("@")) == true)
        field.text = "Lunch "
        typing.read(Field(kind: .email, returnKey: .go))
        #expect(typing.plane == .small)
    }

    /// Two thumbs typing fast: the second lands before the first lifts, and both keys go in, in order.
    @Test func aSecondFingerCountsTheFirstsKey() {
        let field = HandField(), typing = model(field)
        typing.send(.down(.text("O")))
        typing.send(.down(.text("k")))
        typing.send(.up)
        #expect(field.text == "Ok")
        #expect(typing.touch == .idle)
    }

    /// A held delete repeats on its own, and stops when the keys go away or iOS takes the touch: it deletes nothing more.
    @Test func aHeldDeleteStopsWhenTheKeysGoAway() async throws {
        let field = HandField(), clock = DrivenTime(), typing = model(field, time: clock.time)
        field.text = String(repeating: "Bring the blue folder ", count: 4)
        typing.send(.down(.delete))
        #expect(await settle { field.edits.count >= 4 })
        let repeating = try #require(typing.hold)
        typing.stop()
        try #require(typing.touch == .idle)
        await repeating.value
        let deleted = field.edits.count
        #expect(typing.hold == nil)
        await Task.yield()
        #expect(field.edits.count == deleted)
    }

    /// A held letter whose touch is taken away types no accent at the next lift.
    @Test func aHeldLetterTakenAwayTypesNothing() async {
        let field = HandField(), clock = DrivenTime(), typing = model(field, time: clock.time)
        typing.send(.down(.text("e")))
        #expect(await settle { if case .choosing = typing.touch { true } else { false } })
        typing.stop()
        typing.send(.up)
        #expect(field.text.isEmpty)
    }

    /// A letter that changes neither the keys nor the field leaves the keys as they were: they are not drawn again.
    @Test func aPressThatChangesNoKeyRedrawsNone() {
        let field = HandField(), typing = model(field)
        typing.take(.press(.text("L")))
        let redrawn = Mutex(false)
        withObservationTracking { _ = (typing.plane, typing.field) } onChange: { redrawn.withLock { $0 = true } }
        typing.take(.press(.text("u")))
        typing.take(.press(.text("n")))
        #expect(field.text == "Lun")
        #expect(!redrawn.withLock { $0 })
    }

    /// Two thumbs at the start of a sentence: the "I" was drawn as a capital when it landed, but the "H" made the keys
    /// small before it counts, so it goes in as the keys are then: "Hi", as on the system's keyboard.
    @Test func aSecondFingerTypesAsTheKeysAreWhenItCounts() {
        let field = HandField(), typing = model(field)
        typing.send(.down(.text("H")))
        typing.send(.down(.text("I")))
        // Held, it is the small "i" of the keys now: its letter shows over its key, and it offers small accents.
        #expect(typing.touch == .pressing(.text("i")))
        typing.send(.up)
        #expect(field.text == "Hi")
    }

    /// A key touched again while it is held, by another finger, starts its wait over: a delete does not keep the first
    /// one's repeats, and a second "e" typed fast shows no accents before its own hold.
    @Test(arguments: [Key.delete, .text("e")]) func aKeyTouchedAgainWaitsAgain(_ key: Key) async throws {
        let field = HandField(), clock = DrivenTime(isStill: true), typing = model(field, time: clock.time)
        field.text = "Bring the blue folder"
        typing.send(.down(key))
        let first = try #require(typing.hold)
        typing.send(.down(key))
        let second = try #require(typing.hold)
        #expect(second != first)
        typing.stop()
        await first.value
        await second.value
    }

    /// A finger that lands while another is held, whatever the held one does: the held key counts first as a lift would,
    /// an accent shown goes in, a held delete or space just ends, and the new key lands on the keys as they are then.
    @Test(arguments: [
        ("accents", "Lunchèw"), ("moving", "Lunchw"), ("deleting", "Luncw"), ("shift", "LunchW"), ("space", "Lunch w"),
    ]) func aSecondFingerEndsAnyHeldKeyFirst(_ held: String, _ typed: String) async {
        let field = HandField(), clock = DrivenTime(isStill: true), typing = model(field, time: clock.time)
        field.text = "Lunch"
        typing.read(Field())
        #expect(typing.plane == .small)
        let first: [KeyTouch.Event] = switch held {
        case "accents": [.down(.text("e")), .held]
        case "moving": [.down(.space), .held]
        case "deleting": [.down(.delete)]
        case "shift": [.down(.shift)]
        default: [.down(.space)]
        }
        // Each wait the keys started, to see it end before the test's clock goes.
        var holds: [Task<Void, Never>] = []
        for event in first + [.down(.text("w"))] {
            typing.send(event)
            if let hold = typing.hold { holds.append(hold) }
        }
        typing.send(.up)
        #expect(field.text == typed, "\(held)")
        #expect(typing.touch == .idle, "\(held)")
        typing.stop()
        for hold in holds { await hold.value }
    }
}
