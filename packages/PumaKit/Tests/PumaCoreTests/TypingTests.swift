import Foundation
import PumaCore
import Testing

/// What the Puma keyboard's keys do to the field, as the system's keyboard does, and which keys a field gets.
@Suite struct TypingTests {
    private let start = Date(timeIntervalSinceReferenceDate: 800_000_000)

    /// A keyboard come up in `field`, with `before` before the cursor.
    private func typing(_ field: Field = Field(), before: String = "") -> Typing {
        var typing = Typing()
        typing.enter(field, before: before)
        return typing
    }

    @Test func capitalsComeAsTheFieldAsks() {
        let sentences = Field(capitals: .sentences)
        #expect(sentences.wantsCapital(after: ""))
        #expect(sentences.wantsCapital(after: "Lunch is at noon. "))
        #expect(sentences.wantsCapital(after: "Really? "))
        #expect(sentences.wantsCapital(after: "Dear team,\n"))
        #expect(!sentences.wantsCapital(after: "Lunch is at noon."))
        #expect(!sentences.wantsCapital(after: "Lunch is "))
        #expect(Field(capitals: .words).wantsCapital(after: "Acme "))
        #expect(!Field(capitals: .words).wantsCapital(after: "Acme"))
        #expect(Field(capitals: .all).wantsCapital(after: "ACME"))
        #expect(!Field(capitals: .none).wantsCapital(after: ""))
    }

    @Test func theKeyboardOpensOnCapitalsAtTheStartAndSmallLettersInASentence() {
        #expect(typing(before: "").plane == .capitals)
        #expect(typing(before: "Lunch is ").plane == .small)
        #expect(typing(Field(capitals: .none)).plane == .small)
        #expect(typing(Field(kind: .figures)).plane == .figures)
    }

    @Test func aCapitalIsForOneLetterThenTheFieldDecides() {
        var typing = typing()
        #expect(typing.press(.text("L"), at: start, before: "") == [.insert("L")])
        #expect(typing.plane == .small)
        _ = typing.press(.text("."), at: start, before: "Lunch")
        _ = typing.press(.space, at: start.addingTimeInterval(1), before: "Lunch.")
        #expect(typing.plane == .capitals)
    }

    @Test func shiftTappedTwiceLocksTheCapitals() {
        var typing = typing(before: "Lunch ")
        _ = typing.press(.shift, at: start, before: "Lunch ")
        _ = typing.press(.shift, at: start.addingTimeInterval(0.2), before: "Lunch ")
        #expect(typing.plane == .locked)
        _ = typing.press(.text("A"), at: start.addingTimeInterval(1), before: "Lunch ")
        #expect(typing.plane == .locked)
        _ = typing.press(.shift, at: start.addingTimeInterval(2), before: "Lunch A")
        #expect(typing.plane == .small)
    }

    @Test func shiftTappedTwiceSlowlyIsTwoShifts() {
        var typing = typing(before: "Lunch ")
        _ = typing.press(.shift, at: start, before: "Lunch ")
        _ = typing.press(.shift, at: start.addingTimeInterval(1), before: "Lunch ")
        #expect(typing.plane == .small)
    }

    @Test func aDoubleSpaceAfterAWordIsAFullStop() {
        var typing = typing(before: "Lunch")
        #expect(typing.press(.space, at: start, before: "Lunch") == [.insert(" ")])
        #expect(typing.press(.space, at: start.addingTimeInterval(0.2), before: "Lunch ") == [.delete(1), .insert(". ")])
        #expect(typing.plane == .capitals)
        #expect(typing.press(.space, at: start.addingTimeInterval(0.3), before: "Lunch. ") == [.insert(" ")])
    }

    @Test func aDoubleSpaceAfterNoWordIsTwoSpaces() {
        var typing = typing(before: "Lunch.")
        _ = typing.press(.space, at: start, before: "Lunch.")
        #expect(typing.press(.space, at: start.addingTimeInterval(0.2), before: "Lunch. ") == [.insert(" ")])
        var slow = self.typing(before: "Lunch")
        _ = slow.press(.space, at: start, before: "Lunch")
        #expect(slow.press(.space, at: start.addingTimeInterval(1), before: "Lunch ") == [.insert(" ")])
    }

    @Test func aHeldDeleteTakesLettersThenWords() {
        #expect(Typing.deletion(before: "Move the design", repeats: 0) == 1)
        #expect(Typing.deletion(before: "Move the design", repeats: Typing.wordsAfter - 1) == 1)
        #expect(Typing.deletion(before: "Move the design", repeats: Typing.wordsAfter) == 6)
        #expect(Typing.deletion(before: "Move the  ", repeats: Typing.wordsAfter) == 5)
        #expect(Typing.deletion(before: "", repeats: Typing.wordsAfter) == 1)
        var typing = typing(before: "Move the")
        #expect(typing.delete(repeats: Typing.wordsAfter, before: "Move the") == [.delete(3)])
    }

    @Test func returnSpaceTheGlobeAnd123DoWhatTheySay() {
        var typing = typing(before: "Lunch")
        #expect(typing.press(.newLine, at: start, before: "Lunch") == [.insert("\n")])
        #expect(typing.plane == .capitals)
        #expect(typing.press(.globe, at: start, before: "Lunch\n") == [.nextKeyboard])
        #expect(typing.press(.flip, at: start, before: "Lunch\n").isEmpty)
        #expect(typing.plane == .figures)
        _ = typing.press(.text("3"), at: start, before: "Lunch\n")
        _ = typing.press(.space, at: start.addingTimeInterval(1), before: "Lunch\n3")
        #expect(typing.plane == .small)
    }

    @Test func aHeldLetterOffersTheAccentsOfSpanishDutchGermanAndFrench() {
        #expect(Typing.accents(of: "e") == ["è", "é", "ê", "ë"])
        #expect(Typing.accents(of: "E") == ["È", "É", "Ê", "Ë"])
        #expect(Typing.accents(of: "n") == ["ñ"] && Typing.accents(of: "c") == ["ç"] && Typing.accents(of: "s") == ["ß"])
        #expect(Typing.accents(of: "S").isEmpty && Typing.accents(of: "q").isEmpty)
        var typing = typing()
        #expect(typing.type("É", before: "") == [.insert("É")])
        #expect(typing.plane == .small)
    }

    @Test func theFieldIsReadFromUIKitsNumbers() {
        #expect(Field(capitals: 0, keyboard: 7, returnKey: 9) == Field(capitals: .none, kind: .email, returnKey: .done))
        #expect(Field(capitals: nil, keyboard: nil, returnKey: nil) == Field())
        let kinds: [Int: Field.Kind] = [0: .letters, 1: .letters, 2: .figures, 3: .web, 4: .digits, 5: .digits, 6: .letters, 7: .email, 8: .decimal,
                                        9: .letters, 10: .search, 11: .digits, 99: .letters]
        for (number, kind) in kinds { #expect(Field(capitals: 2, keyboard: number, returnKey: 0).kind == kind, "\(number)") }
        #expect(Field(capitals: 9, keyboard: 0, returnKey: 99) == Field())
    }

    @Test func returnShowsTheFieldsWord() {
        #expect(Field.Return.plain.word == nil)
        #expect(Field.Return.go.word == "go" && Field.Return.search.word == "search" && Field.Return.google.word == "search")
        #expect(Field.Return.send.word == "send" && Field.Return.done.word == "done" && Field.Return.goOn.word == "continue")
    }
}
