import Foundation
import FoundationModels
@testable import PumaAdapters
import PumaCore
import Testing

/// Apple's model as these tests see it: one window of 4,096 tokens for the instructions, what it reads and what it writes,
/// a token being a few characters. It rambles: it writes up to its bound, and fills the window when it has none; only a
/// short text gets a shorter note, a third of it.
final class ModelWindow {
    let tokens = 4_096, perToken: Int
    private(set) var calls: [(instructions: String, prompt: String, answer: Int)] = []
    var tooBig: (String, String) -> Bool = { _, _ in false }

    init(perToken: Int = 4) { self.perToken = perToken }

    var boiled: [String] { calls.filter { !$0.instructions.hasPrefix("You write") }.map(\.prompt) }

    var model: AppleWriter.Model {
        { [self] instructions, prompt, answer, onText in
            calls.append((instructions, prompt, answer))
            let read = (instructions.count + prompt.count) / perToken
            if tooBig(instructions, prompt) || read + min(answer, tokens) > tokens { throw ModelWindow.exceeded }
            let written = String(repeating: "- ACME keeps talking about \(prompt.prefix(12))\n", count: 100).prefix(min(min(answer, tokens) * perToken, max(prompt.count / 3, 1)))
            await onText?(String(written))
            return String(written)
        }
    }

    static let exceeded = LanguageModelSession.GenerationError.exceededContextWindowSize(.init(debugDescription: "Exceeded model context window size"))
}

/// Invented meetings, one long line each, as speech recognition leaves a talk of one voice.
enum InventedTalk {
    static func english(words: Int) -> String {
        sentences(words) { "The ACME team moves the pricing review, point \($0), to Friday morning." }
    }

    static func spanish(words: Int) -> String {
        sentences(words) { "El equipo de ACME mueve la revisión de precios, punto \($0), al viernes por la mañana." }
    }

    static func unpunctuated(words: Int) -> String {
        sentences(words) { "the acme team moves the pricing review point \($0) to friday morning" }
    }

    private static func sentences(_ words: Int, _ one: (Int) -> String) -> String {
        var out: [String] = [], count = 0
        while count < words {
            out.append(one(out.count))
            count += out[out.count - 1].split(separator: " ").count
        }
        return out.joined(separator: " ")
    }
}

@Suite struct AppleWindowTests {
    private static func meeting(_ said: String) -> WritingTask {
        var note = Note(kind: .notetaker, date: Date(timeIntervalSinceReferenceDate: 820_000_000))
        note.title = "ACME pricing review"
        note.text = said
        return .summary(of: Material.meeting(note, me: "You"))
    }

    static let talks: [(name: String, said: String, perToken: Int)] = [
        ("34 minutes", InventedTalk.english(words: 6_500), 4), ("two hours", InventedTalk.english(words: 18_000), 4),
        ("Spanish", InventedTalk.spanish(words: 6_500), 3), ("no punctuation", InventedTalk.unpunctuated(words: 6_500), 4),
    ]

    @Test(arguments: talks) func aLongMeetingIsSummarizedWithinTheWindow(_ talk: (name: String, said: String, perToken: Int)) async throws {
        let window = ModelWindow(perToken: talk.perToken)
        let summary = try await AppleWriter.write(Self.meeting(talk.said), model: window.model) { _ in }
        #expect(!summary.isEmpty, "\(talk.name)")
        #expect(window.calls.allSatisfy { ($0.instructions.count + $0.prompt.count) / talk.perToken + $0.answer <= window.tokens })
        let first = window.boiled.prefix { !$0.hasPrefix("- ACME keeps") }.joined().replacingOccurrences(of: "\n", with: "")
        #expect(first == talk.said, "every piece of \(talk.name) is read once, in order")
    }

    @Test func aPieceTooBigForTheWindowIsCutInTwoAndNoneIsLost() async throws {
        let said = InventedTalk.english(words: 1_300), window = ModelWindow()
        window.tooBig = { _, prompt in prompt.count > 2_000 }
        let notes = try await AppleWriter.boiled(AppleWriter.pieces(of: said, size: 6_000)) { try await window.model("Note", $0, 50, nil) }
        let read = window.calls.map(\.prompt).filter { $0.count <= 2_000 }
        #expect(read.count == notes.count && read.count >= 4)
        #expect(read.joined().replacingOccurrences(of: "\n", with: "") == said)
    }

    @Test func aPieceIsNotCutBelowTheSmallestAndTheNoteSaysSo() async {
        let window = ModelWindow()
        window.tooBig = { _, _ in true }
        await #expect(throws: AppleTrouble.unreadable) { try await AppleWriter.write(Self.meeting(InventedTalk.english(words: 1_600)), model: window.model) { _ in } }
        #expect(window.calls.allSatisfy { $0.prompt.count >= AppleWriter.smallest } && window.calls.count < 40)
    }

    @Test func theLastCallTooBigIsBoiledDownOnceMore() async throws {
        let window = ModelWindow()
        window.tooBig = { instructions, prompt in instructions.hasPrefix("You write") && prompt.count > 2_000 }
        let summary = try await AppleWriter.write(Self.meeting(InventedTalk.english(words: 6_500)), model: window.model) { _ in }
        let last = window.calls.filter { $0.instructions.hasPrefix("You write") }
        #expect(!summary.isEmpty && last.count == 2 && last[1].prompt.count <= 2_000)
    }

    @Test func aLastCallThatNeverFitsEnds() async {
        let window = ModelWindow()
        window.tooBig = { instructions, _ in instructions.hasPrefix("You write") }
        await #expect(throws: AppleTrouble.unreadable) { try await AppleWriter.write(Self.meeting(InventedTalk.english(words: 6_500)), model: window.model) { _ in } }
        #expect(window.calls.filter { $0.instructions.hasPrefix("You write") }.count <= 4)
    }

    @Test func aShortMeetingIsReadInOneCall() async throws {
        let window = ModelWindow()
        _ = try await AppleWriter.write(Self.meeting("We keep the old supplier."), model: window.model) { _ in }
        #expect(window.calls.count == 1 && window.calls[0].answer == AppleWriter.summaryTokens)
    }

    private static func summary(_ answer: String) async throws -> String {
        try await AppleWriter.write(Self.meeting("We keep the old supplier."), model: { _, _, _, _ in answer }) { _ in }
    }

    private static let bullets = String(repeating: "- ACME moves the pricing review to Friday\n", count: 80)

    @Test func aListStoppedByItsBoundLeavesOutOnlyItsUnfinishedLine() async throws {
        let summary = try await Self.summary(Self.bullets + "- ACME moves the pri")
        #expect(summary == Self.bullets.trimmingCharacters(in: .newlines), "every whole bullet is kept, though none ends in a full stop")
    }

    @Test func oneLongParagraphStoppedByItsBoundEndsOnItsLastWholeSentence() async throws {
        let said = String(repeating: "ACME moves the pricing review to Friday. ", count: 80)
        #expect(try await Self.summary(said + "ACME moves the pri") == said.trimmingCharacters(in: .whitespaces))
    }

    @Test func aHeadingLeftLastWithNothingUnderItIsLeftOut() async throws {
        let summary = try await Self.summary(Self.bullets + "\n## Next steps\n- Alex sends the pri")
        #expect(summary == Self.bullets.trimmingCharacters(in: .newlines))
    }

    @Test func anAnswerTooShortToReachItsBoundIsKeptAsItIs() async throws {
        let short = "# ACME supplier\n## Next steps\n- Keep the old supplier"
        #expect(try await Self.summary(short) == short)
    }

    @Test func aStopBetweenPiecesStopsThere() async {
        let calls = Task { () -> Int in
            let window = ModelWindow()
            window.tooBig = { _, _ in
                withUnsafeCurrentTask { $0?.cancel() }
                return false
            }
            do {
                _ = try await AppleWriter.write(Self.meeting(InventedTalk.english(words: 6_500)), model: window.model) { _ in }
                return -1
            } catch is CancellationError { return window.calls.count } catch { return -2 }
        }
        #expect(await calls.value == 1, "the stop is kept as a stop, and no piece is read after it")
    }

    @Test func ownNotesThatNeverFitAreSaidToBeTooLong() async {
        var note = Note(kind: .notetaker, date: Date(timeIntervalSinceReferenceDate: 820_000_000))
        note.text = "We keep the old supplier."
        note.thoughts = String(repeating: "Ask ACME about the ladders. ", count: 140)
        let window = ModelWindow()
        window.tooBig = { instructions, _ in instructions.hasPrefix("You write") }
        await #expect(throws: AppleTrouble.tooLong) { try await AppleWriter.write(.summary(of: Material.meeting(note, me: "You")), model: window.model) { _ in } }
        #expect(window.calls.count == 1)
    }

    @Test func ownNotesThatFitWithLessSaidAreKept() async throws {
        var note = Note(kind: .notetaker, date: Date(timeIntervalSinceReferenceDate: 820_000_000))
        note.text = InventedTalk.english(words: 350)
        note.thoughts = String(repeating: "Ask ACME about the ladders. ", count: 140)
        let window = ModelWindow(), material = Material.meeting(note, me: "You")
        window.tooBig = { instructions, prompt in instructions.hasPrefix("You write") && prompt.count > material.known.count + 1_500 }
        let summary = try await AppleWriter.write(.summary(of: material), model: window.model) { _ in }
        #expect(!summary.isEmpty && material.known.count > 3_900 && material.said.count > 2_000)
        #expect(window.calls.last?.prompt.hasPrefix(material.known) == true, "the person's own notes are kept whole")
    }

    @Test func aModelThatCannotBeAskedSaysWhy() {
        #expect(AppleTrouble.unavailable(.available) == nil)
        #expect(AppleTrouble.unavailable(.unavailable(.modelNotReady)) == AppleTrouble.notReady)
        #expect(AppleTrouble.unavailable(.unavailable(.deviceNotEligible)) == AppleTrouble.noDevice)
        #expect(AppleTrouble.unavailable(.unavailable(.appleIntelligenceNotEnabled)) == AppleTrouble.off)
    }

    static let context = LanguageModelSession.GenerationError.Context(debugDescription: "raw")
    static let troubles: [(LanguageModelSession.GenerationError, WritingError)] = [
        (.exceededContextWindowSize(context), AppleTrouble.unreadable), (.assetsUnavailable(context), AppleTrouble.notReady),
        (.guardrailViolation(context), AppleTrouble.refused), (.refusal(.init(transcriptEntries: []), context), AppleTrouble.refused),
        (.unsupportedLanguageOrLocale(context), AppleTrouble.language), (.rateLimited(context), AppleTrouble.busy),
        (.concurrentRequests(context), AppleTrouble.busy), (.decodingFailure(context), AppleTrouble.stopped),
        (.unsupportedGuide(context), AppleTrouble.stopped),
    ]

    @Test(arguments: troubles) func everyTroubleOfTheModelIsSaidInPumasWords(_ trouble: (LanguageModelSession.GenerationError, WritingError)) async {
        await #expect(throws: trouble.1) { try await AppleWriter.write(Self.meeting("Hi."), model: { _, _, _, _ in throw trouble.0 }) { _ in } }
    }

    @Test func aStopStaysAStopAndAnyOtherErrorIsSaid() async {
        await #expect(throws: CancellationError.self) { try await AppleWriter.write(Self.meeting("Hi."), model: { _, _, _, _ in throw CancellationError() }) { _ in } }
        await #expect(throws: AppleTrouble.stopped) { try await AppleWriter.write(Self.meeting("Hi."), model: { _, _, _, _ in throw URLError(.unknown) }) { _ in } }
    }

    static let sentences = [
        AppleTrouble.off, AppleTrouble.noDevice, AppleTrouble.notReady, AppleTrouble.tooLong, AppleTrouble.unreadable, AppleTrouble.language, AppleTrouble.refused,
        AppleTrouble.busy, AppleTrouble.stopped,
    ].compactMap(\.errorDescription)

    @Test func theSentencesSayWhatIsTrueHere() {
        #if os(macOS)
        #expect(Writer.mac.name == "This Mac" && AppleTrouble.off.errorDescription?.contains("System Settings") == true)
        #expect(AppleTrouble.unreadable.errorDescription?.hasSuffix("Or choose Claude or ChatGPT in Settings, Agents.") == true)
        #else
        #expect(Writer.mac.name == "Apple's model")
        let macOnly = ["Mac", "System Settings", "Claude", "ChatGPT", "Agents"]
        #expect(!Self.sentences.contains { sentence in macOnly.contains { word in sentence.contains(word) } })
        #expect(AppleTrouble.off.errorDescription == "Apple Intelligence is off. Turn it on in Settings, Apple Intelligence & Siri, then try again.")
        #endif
    }
}
