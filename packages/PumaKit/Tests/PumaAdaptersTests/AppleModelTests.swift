import Foundation
import FoundationModels
@testable import PumaAdapters
import PumaCore
import Testing

/// Apple's real model on the four invented talks. It runs only where PUMA_REAL_MODEL is set, on a Mac or phone with Apple
/// Intelligence on, and writes what it measured to the file that variable names.
@Suite(.serialized, .enabled(if: ProcessInfo.processInfo.environment["PUMA_REAL_MODEL"] != nil))
struct AppleModelTests {
    /// What one talk took: the summary, the pieces of the first round, the rounds of boiling down and the seconds. A
    /// boil-down of what was said is round 1; one of notes made in round n is round n + 1.
    final class Run {
        var summary = "", answer = "", pieces = 0, rounds = 0, seconds = 0.0
        private var notes: [(round: Int, text: String)] = []
        var endsWhole: Bool { summary.trimmingCharacters(in: .whitespacesAndNewlines).last.map { ".!?".contains($0) } ?? false }
        /// The model's answer was stopped by its bound, and the writer ended it on its last whole line.
        var trimmed: Bool { summary != answer }
        /// Too short to have reached its bound, so nothing was cut.
        var withinBound: Bool { summary.count < AppleWriter.summaryTokens * 2 }

        func count(_ prompt: String, _ written: String, said: String) {
            let head = String(prompt.prefix(40))
            let round = said.contains(head) ? 1 : 1 + (notes.last { $0.text.contains(head) }?.round ?? notes.map(\.round).max() ?? 0)
            notes.append((round, written))
            pieces += round == 1 ? 1 : 0
            rounds = max(rounds, round)
        }
    }

    static func run(_ said: String) async throws -> Run {
        var note = Note(kind: .notetaker, date: Date(timeIntervalSinceReferenceDate: 820_000_000))
        note.title = "ACME pricing review"
        note.text = said
        let run = Run(), start = Date()
        let summary = try await AppleWriter.write(.summary(of: Material.meeting(note, me: "You")), model: { instructions, prompt, answer, onText in
            let written = try await AppleWriter.apple(instructions, prompt, answer, onText)
            if answer == AppleWriter.noteTokens { run.count(prompt, written, said: said) } else { run.answer = written }
            return written
        }) { _ in }
        run.summary = summary
        run.seconds = Date().timeIntervalSince(start)
        return run
    }

    @Test(arguments: AppleWindowTests.talks) func theRealModelSummarizesAnInventedTalk(_ talk: (name: String, said: String, perToken: Int)) async throws {
        print("availability: \(SystemLanguageModel.default.availability)")
        try #require(AppleTrouble.unavailable(SystemLanguageModel.default.availability) == nil, "Apple Intelligence is on here")
        let run = try await Self.run(talk.said)
        let line = "| \(talk.name) | \(Int(run.seconds)) s | \(run.pieces) | \(run.rounds) | \(run.endsWhole ? "yes" : "no") | \(run.summary.count) | \(run.trimmed ? "yes" : "no") | …\(run.summary.suffix(60).replacingOccurrences(of: "\n", with: " ")) |\n"
        if let path = ProcessInfo.processInfo.environment["PUMA_REAL_MODEL"], let file = FileHandle(forWritingAtPath: path) {
            file.seekToEndOfFile()
            file.write(Data(line.utf8))
            try file.close()
            try Data("# \(talk.name)\n\(run.summary)\n\n".utf8).write(to: URL(fileURLWithPath: path + ".\(talk.perToken)\(talk.said.count).txt"))
        }
        print(line)
        #expect(!run.summary.isEmpty && (run.endsWhole || run.withinBound || run.trimmed), "\(talk.name) is not cut by its bound")
    }
}
