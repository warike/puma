import Foundation
import PumaCore
@testable import PumaUI
import SwiftUI
import Testing

/// A two-hour note, invented: 18,000 words at the pace of speech, with speakers, with none (one turn), or said without
/// a stop (one sentence), put into turns the way a recording is.
enum LongNote: String, CaseIterable, Sendable {
    case named, oneTurn, unpunctuated

    static let words = 18_000
    private static let vocabulary = ("the acme garden needs a new fence before the spring fair so we paint it blue and order more wood from the "
        + "shop near the river while the office plans the budget for lamps tables and a bigger window in the meeting room").split(separator: " ")

    var turns: [Turn] { Transcript.turns(room: said, call: []) }

    var said: [Word] {
        var said: [Word] = [], time = 0.0
        for index in 0..<Self.words {
            let ends = index % 12 == 11, word = Self.vocabulary[(index * 7 + index / 31) % Self.vocabulary.count]
            let speaker = self == .named ? "Speaker \(index / 60 % 3 + 1)" : nil
            said.append(Word(ends && self != .unpunctuated ? word + "." : String(word), start: time, end: time + 0.3, speaker: speaker))
            time += ends ? 0.9 : 0.4
        }
        return said
    }
}

/// The Transcript page, where a person reads it: the size of an iPhone.
@MainActor @Suite struct LongTranscriptTests {
    static let phone = CGSize(width: 393, height: 852)
    /// A few screens of bubbles: what lies in view and what the scroll lays out ahead of it.
    static let fewScreens = 60

    /// Opened at its end, a long note lays out only the lines near it, whether or not it has speakers and stops.
    @Test(arguments: LongNote.allCases) func aLongNoteLaysOutOnlyTheLinesInView(_ note: LongNote) {
        let built = LinesBuilt(), turns = note.turns
        let shown = Shown(Conversation(turns, offersWayDown: true).environment(\.linesBuilt, built), size: Self.phone)
        defer { shown.close() }
        #expect(built.lines.count <= Self.fewScreens, "\(note.rawValue): \(built.lines.count) lines laid out")
        #expect(built.characters <= Self.fewScreens * Transcript.longestLine, "\(note.rawValue): \(built.characters) characters laid out")
        #expect(built.lines.contains(Transcript.Line.Place(turn: turns.count - 1, line: (Transcript.lines(turns).last?.id.line ?? 0))), "\(note.rawValue): its end is not in view")
    }

    /// While it records, a new word lays out again only the line it lands in, and a new turn only its own line: the
    /// lines of the turns before stay as they were.
    @Test func aNewWordLaysOutOnlyTheLineItLandsIn() {
        let built = LinesBuilt()
        var turns = (0..<24).map { Turn(who: $0.isMultiple(of: 2) ? "You" : "Them", sentences: ["Turn \($0) is about the acme fence.", "Then we paint it blue."]) }
        let shown = Shown(Conversation(turns).environment(\.linesBuilt, built), size: Self.phone)
        defer { shown.close() }
        #expect(!built.lines.isEmpty)

        built.reset()
        turns[23].sentences[1] += " Tomorrow"
        turns[23].unsure = [0, 9]
        shown.show(Conversation(turns).environment(\.linesBuilt, built))
        #expect(built.lines == [Transcript.Line.Place(turn: 23, line: 1)])

        built.reset()
        turns.append(Turn(who: "You", sentences: ["Agreed."]))
        shown.show(Conversation(turns).environment(\.linesBuilt, built))
        #expect(built.lines == [Transcript.Line.Place(turn: 24, line: 0)])
    }

    /// What Copy and Share write is every word as it was said, in order, and the lines on the page hold the same words.
    @Test(arguments: LongNote.allCases) func copyAndShareWriteTheWordsAsSaid(_ note: LongNote) {
        let turns = note.turns, text = Transcript.text(turns)
        let written = text.split(separator: "\n\n").map { $0.hasPrefix("Speaker ") ? $0.drop { $0 != ":" }.dropFirst(2) : $0 }
        #expect(written.flatMap { $0.split(separator: " ").map(String.init) } == note.said.map(\.text))
        #expect(turns.count == (note == .named ? 300 : 1) && text.count > 100_000)
        let lines = Dictionary(grouping: Transcript.lines(turns), by: \.id.turn)
        #expect(turns.indices.map { lines[$0, default: []].map(\.text).joined(separator: " ") } == turns.map { $0.sentences.joined(separator: " ") })
        var saved = Note(kind: .notetaker)
        saved.write(turns)
        #expect(Material.shared(saved, voices: Voices()) == text)
    }
}

/// How long the page takes to open, how much it lays out and keeps, and how smoothly it scrolls, for each long note.
/// Off unless `PUMA_TRANSCRIPT_BENCH` is set (`TEST_RUNNER_PUMA_TRANSCRIPT_BENCH=1` through xcodebuild); prints a
/// `BENCH` line a note. What it measures is in `docs/bench.md`.
@MainActor @Suite struct LongTranscriptBench {
    private static let runs = Int(ProcessInfo.processInfo.environment["PUMA_TRANSCRIPT_BENCH"] ?? "") ?? 0

    @Test(.enabled(if: runs > 0)) func openingAndScrollingALongNote() {
        let clock = ContinuousClock()
        for note in LongNote.allCases {
            let turns = note.turns
            var opens: [Double] = [], lines = 0, characters = 0, memory = 0.0, hitches = 0.0, scrolled = 0
            for run in 0..<Self.runs {
                let built = LinesBuilt(), before = Shown.footprint()
                var shown: Shown?
                opens.append(clock.measure { shown = Shown(Conversation(turns, offersWayDown: true).environment(\.linesBuilt, built), size: LongTranscriptTests.phone) }.milliseconds)
                guard let shown else { continue }
                if run == 0 {
                    (lines, characters, memory) = (built.lines.count, built.characters, Shown.footprint() - before)
                    // Three screens a second up the note, for two seconds at 60 frames a second: the time past each frame's due.
                    var late = 0.0
                    for _ in 0..<120 {
                        let frame = clock.measure { shown.scroll(by: 40) }.milliseconds
                        late += max(0, frame - 1000 / 60)
                    }
                    (hitches, scrolled) = (late / 2, built.lines.count)
                }
                shown.close()
            }
            opens.sort()
            print(String(format: "BENCH transcript %@ words %d turns %d open ms median %.1f min %.1f max %.1f lines %d characters %d memory MB %.1f hitch ms/s %.1f lines after scroll %d",
                         note.rawValue, LongNote.words, turns.count, opens[opens.count / 2], opens[0], opens[opens.count - 1], lines, characters, memory, hitches, scrolled))
        }
    }
}

extension Duration {
    var milliseconds: Double { Double(components.seconds) * 1000 + Double(components.attoseconds) / 1e15 }
}
