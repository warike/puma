import Foundation
import FoundationModels
@testable import PumaAdapters
import PumaCore
import Testing

/// Apple's model as these tests see it: one window of 4,096 tokens for the instructions, what it reads and what it writes,
/// a token being a few characters. It rambles: it writes up to its bound, and fills the window when it has none; only a
/// short text gets a shorter note, a third of it.
final class Window {
    let tokens = 4_096, perToken: Int
    private(set) var calls: [(instructions: String, prompt: String, answer: Int)] = []
    var tooBig: (String, String) -> Bool = { _, _ in false }

    init(perToken: Int = 4) { self.perToken = perToken }

    var boiled: [String] { calls.filter { !$0.instructions.hasPrefix("You write") }.map(\.prompt) }

    var model: AppleWriter.Model {
        { [self] instructions, prompt, answer, onText in
            calls.append((instructions, prompt, answer))
            let read = (instructions.count + prompt.count) / perToken
            if tooBig(instructions, prompt) || read + min(answer, tokens) > tokens { throw Window.exceeded }
            let written = String(repeating: "- ACME keeps talking about \(prompt.prefix(12))\n", count: 100).prefix(min(min(answer, tokens) * perToken, max(prompt.count / 3, 1)))
            await onText(String(written))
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
        let window = Window(perToken: talk.perToken)
        let summary = try await AppleWriter.write(Self.meeting(talk.said), model: window.model) { _ in }
        #expect(!summary.isEmpty, "\(talk.name)")
        #expect(window.calls.allSatisfy { ($0.instructions.count + $0.prompt.count) / talk.perToken + $0.answer <= window.tokens })
        let first = window.boiled.prefix { !$0.hasPrefix("- ACME keeps") }.joined().replacingOccurrences(of: "\n", with: "")
        #expect(first == talk.said, "every piece of \(talk.name) is read once, in order")
    }

    @Test func aPieceTooBigForTheWindowIsCutInTwoAndNoneIsLost() async throws {
        let said = InventedTalk.english(words: 1_300), window = Window()
        window.tooBig = { _, prompt in prompt.count > 2_000 }
        let notes = try await AppleWriter.boiled(AppleWriter.pieces(of: said, size: 6_000)) { try await window.model("Note", $0, 50) { _ in } }
        let read = window.calls.map(\.prompt).filter { $0.count <= 2_000 }
        #expect(read.count == notes.count && read.count >= 4)
        #expect(read.joined().replacingOccurrences(of: "\n", with: "") == said)
    }

    @Test func aPieceIsNotCutBelowTheSmallestAndTheNoteSaysSo() async {
        let window = Window()
        window.tooBig = { _, _ in true }
        await #expect(throws: AppleTrouble.unreadable) { try await AppleWriter.write(Self.meeting(InventedTalk.english(words: 1_600)), model: window.model) { _ in } }
        #expect(window.calls.allSatisfy { $0.prompt.count >= AppleWriter.smallest } && window.calls.count < 40)
    }

    @Test func theLastCallTooBigIsBoiledDownOnceMore() async throws {
        let window = Window()
        window.tooBig = { instructions, prompt in instructions.hasPrefix("You write") && prompt.count > 3_000 }
        let summary = try await AppleWriter.write(Self.meeting(InventedTalk.english(words: 6_500)), model: window.model) { _ in }
        let last = window.calls.filter { $0.instructions.hasPrefix("You write") }
        #expect(!summary.isEmpty && last.count == 2 && last[1].prompt.count <= 3_000)
    }

    @Test func aLastCallThatNeverFitsEnds() async {
        let window = Window()
        window.tooBig = { instructions, _ in instructions.hasPrefix("You write") }
        await #expect(throws: AppleTrouble.unreadable) { try await AppleWriter.write(Self.meeting(InventedTalk.english(words: 6_500)), model: window.model) { _ in } }
        #expect(window.calls.filter { $0.instructions.hasPrefix("You write") }.count <= 4)
    }

    @Test func aShortMeetingIsReadInOneCall() async throws {
        let window = Window()
        _ = try await AppleWriter.write(Self.meeting("We keep the old supplier."), model: window.model) { _ in }
        #expect(window.calls.count == 1 && window.calls[0].answer == AppleWriter.summaryTokens)
    }

    @Test(arguments: ["first line\nsecond line\n", "one two three four five six", String(repeating: "x", count: 901), "ab\n" + String(repeating: "y", count: 40)])
    func halvesKeepEveryCharacter(_ text: String) {
        let (first, second) = AppleWriter.halves(of: text)
        #expect(first + second == text && !first.isEmpty && !second.isEmpty)
        #expect(first.count >= text.count / 4 && second.count >= text.count / 4)
    }

    @Test func halvesCutAtALineOrElseASpace() {
        #expect(AppleWriter.halves(of: "aaaa bbbb\ncccc dddd\n") == ("aaaa bbbb\n", "cccc dddd\n"))
        #expect(AppleWriter.halves(of: "aaaa bbbb cccc dddd") == ("aaaa bbbb ", "cccc dddd"))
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
        AppleTrouble.off, AppleTrouble.notReady, AppleTrouble.tooLong, AppleTrouble.unreadable, AppleTrouble.language, AppleTrouble.refused,
        AppleTrouble.busy, AppleTrouble.stopped,
    ].compactMap(\.errorDescription)

    @Test func theSentencesSayWhatIsTrueHere() {
        #if os(macOS)
        #expect(Writer.mac.name == "This Mac" && AppleTrouble.off.errorDescription?.contains("System Settings") == true)
        #expect(AppleTrouble.unreadable.errorDescription?.hasSuffix("Or choose Claude or ChatGPT in Settings, Agents.") == true)
        #else
        #expect(Writer.mac.name == "Apple's model")
        #expect(!Self.sentences.contains { ["Mac", "System Settings", "Claude", "ChatGPT", "Agents"].contains(where: $0.contains) })
        #expect(AppleTrouble.off.errorDescription == "Apple Intelligence is off. Turn it on in Settings, Apple Intelligence & Siri, then try again.")
        #endif
    }
}
