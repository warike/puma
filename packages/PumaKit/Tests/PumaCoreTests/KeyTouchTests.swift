import PumaCore
import Testing

/// Every move of a finger on the keys, allowed and refused: each state meets each event once.
@Suite struct KeyTouchTests {
    static let states: [String: KeyTouch] = [
        "idle": .idle, "on e": .pressing(.text("e")), "on q": .pressing(.text("q")), "on space": .pressing(.space), "on shift": .pressing(.shift),
        "choosing": .choosing(.text("e"), accents: ["è", "é", "ê", "ë"], chosen: 0), "deleting": .deleting(repeats: 2), "moving": .moving(moved: 1),
    ]
    static let events: [String: KeyTouch.Event] = [
        "down on w": .down(.text("w")), "down on delete": .down(.delete), "over w": .over(.text("w")), "over delete": .over(.delete),
        "held": .held, "tick": .tick, "slide": .slide(3.5 * Typing.pointsPerCharacter), "chose 2": .chose(2), "chose 9": .chose(9),
        "up": .up, "cancel": .cancel,
    ]

    typealias Outcome = (KeyTouch, [KeyTouch.Effect])
    static let allowed: [String: Outcome] = [
        "idle + down on w": (.pressing(.text("w")), [.click]),
        "idle + down on delete": (.deleting(repeats: 0), [.click, .delete(repeats: 0)]),
        // A letter slides to the letter under the finger; other keys stay pressed.
        "on e + over w": (.pressing(.text("w")), []), "on q + over w": (.pressing(.text("w")), []),
        // A held letter with accents shows them; the held space moves the cursor.
        "on e + held": (.choosing(.text("e"), accents: ["è", "é", "ê", "ë"], chosen: 0), []),
        "on space + held": (.moving(moved: 0), []),
        "choosing + chose 2": (.choosing(.text("e"), accents: ["è", "é", "ê", "ë"], chosen: 2), []),
        "choosing + chose 9": (.choosing(.text("e"), accents: ["è", "é", "ê", "ë"], chosen: 3), []),
        "deleting + tick": (.deleting(repeats: 3), [.delete(repeats: 3)]),
        "moving + slide": (.moving(moved: 3), [.move(2)]),
        "on e + up": (.idle, [.press(.text("e"))]), "on q + up": (.idle, [.press(.text("q"))]),
        "on space + up": (.idle, [.press(.space)]), "on shift + up": (.idle, [.press(.shift)]),
        "choosing + up": (.idle, [.type("è")]),
        "deleting + up": (.idle, []), "moving + up": (.idle, []),
        "on e + cancel": (.idle, []), "on q + cancel": (.idle, []), "on space + cancel": (.idle, []), "on shift + cancel": (.idle, []),
        "choosing + cancel": (.idle, []), "deleting + cancel": (.idle, []), "moving + cancel": (.idle, []),
        // A second finger lands while the first is down: the first counts as lifted, and the touch follows the second.
        "on e + down on w": (.pressing(.text("w")), [.press(.text("e")), .click]),
        "on q + down on w": (.pressing(.text("w")), [.press(.text("q")), .click]),
        "on space + down on w": (.pressing(.text("w")), [.press(.space), .click]),
        "on shift + down on w": (.pressing(.text("w")), [.press(.shift), .click]),
        "on e + down on delete": (.deleting(repeats: 0), [.press(.text("e")), .click, .delete(repeats: 0)]),
        "on q + down on delete": (.deleting(repeats: 0), [.press(.text("q")), .click, .delete(repeats: 0)]),
        "on space + down on delete": (.deleting(repeats: 0), [.press(.space), .click, .delete(repeats: 0)]),
        "on shift + down on delete": (.deleting(repeats: 0), [.press(.shift), .click, .delete(repeats: 0)]),
        "choosing + down on w": (.pressing(.text("w")), [.type("è"), .click]),
        "choosing + down on delete": (.deleting(repeats: 0), [.type("è"), .click, .delete(repeats: 0)]),
        "deleting + down on w": (.pressing(.text("w")), [.click]), "deleting + down on delete": (.deleting(repeats: 0), [.click, .delete(repeats: 0)]),
        "moving + down on w": (.pressing(.text("w")), [.click]), "moving + down on delete": (.deleting(repeats: 0), [.click, .delete(repeats: 0)]),
    ]

    static let moves = states.keys.sorted().flatMap { state in events.keys.sorted().map { "\(state) + \($0)" } }

    private func take(_ move: String) -> Outcome {
        let parts = move.components(separatedBy: " + ")
        var touch = Self.states[parts[0]]!
        let effects = touch.take(Self.events[parts[1]]!)
        return (touch, effects)
    }

    @Test func everyAllowedMoveIsAMoveOfTheTable() {
        #expect(Set(Self.allowed.keys).isSubset(of: Set(Self.moves)))
    }

    @Test(arguments: KeyTouchTests.moves.filter { KeyTouchTests.allowed[$0] != nil }) func anAllowedMove(_ move: String) {
        let (touch, effects) = take(move), wanted = Self.allowed[move]!
        #expect(touch == wanted.0, "\(move)")
        #expect(effects == wanted.1, "\(move)")
    }

    @Test(arguments: KeyTouchTests.moves.filter { KeyTouchTests.allowed[$0] == nil }) func aRefusedMove(_ move: String) {
        let (touch, effects) = take(move)
        #expect(touch == Self.states[move.components(separatedBy: " + ")[0]]!, "\(move)")
        #expect(effects.isEmpty, "\(move)")
    }

    /// The key under the finger looks pressed, and so do a held delete and the held space; a held letter shows its accents.
    @Test func theKeyUnderTheFingerLooksPressed() {
        #expect(KeyTouch.pressing(.shift).pressed == .shift && KeyTouch.pressing(.text("e")).pressed == .text("e"))
        #expect(KeyTouch.deleting(repeats: 4).pressed == .delete && KeyTouch.moving(moved: 2).pressed == .space)
        #expect(KeyTouch.idle.pressed == nil && KeyTouch.choosing(.text("e"), accents: ["é"], chosen: 0).pressed == nil)
    }

    @Test func theLetterUnderTheFingerShowsOverIt() {
        #expect(KeyTouch.pressing(.text("e")).shown == .text("e"))
        #expect(KeyTouch.idle.shown == nil && KeyTouch.deleting(repeats: 0).shown == nil)
    }
}
