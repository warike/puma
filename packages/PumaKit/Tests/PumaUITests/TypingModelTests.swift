import Foundation
import PumaCore
import PumaMocks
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
        #expect(typing.typing.plane == .capitals)
        for key: Key in [.text("L"), .text("u"), .space] { typing.take(.press(key)) }
        #expect(field.text == "Lu ")
        #expect(typing.typing.plane == .small)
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
        #expect(typing.typing.field.kind == .email)
        #expect(typing.lines(showsGlobe: false).last?.keys.map(\.key).contains(.text("@")) == true)
        field.text = "Lunch "
        typing.read(Field(kind: .email, returnKey: .go))
        #expect(typing.typing.plane == .small)
    }
}
