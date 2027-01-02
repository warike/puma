import Foundation
import PumaCore
import Testing

/// What a question about every meeting costs: the search and the material, on 1,000 invented meetings, ten of them two
/// hours long. Off unless `PUMA_SEARCH_BENCH` is set:
/// `PUMA_SEARCH_BENCH=9 swift test -c release --filter MeetingSearchBench`, for 9 runs of each question.
private let runs = Int(ProcessInfo.processInfo.environment["PUMA_SEARCH_BENCH"] ?? "") ?? 0

@Suite struct MeetingSearchBench {
    private static let questions = ["What did I promise Ilse about the lantern order?", "How many calls did I have with Tobiah?", "When is the kiln deposit due?"]

    @Test(.enabled(if: runs > 0)) func aThousandMeetings() {
        let notes = Self.library()
        let words = notes.reduce(0) { $0 + $1.wordCount }
        print("BENCH meetings \(notes.count) words \(words) runs \(runs)")
        let clock = ContinuousClock()
        for question in Self.questions {
            var times: [Double] = [], size = 0
            for _ in 0..<runs {
                let took = clock.measure { size = Material.allMeetings(notes, question: question).text.count }
                times.append(Double(took.components.attoseconds) / 1e15 + Double(took.components.seconds) * 1e3)
            }
            times.sort()
            print(String(format: "BENCH ms median %.1f min %.1f max %.1f letters %d  %@", times[times.count / 2], times[0], times[times.count - 1], size, question))
        }
    }

    /// The phone's search of 300 of the same notes, against the Mac's for a question about them: the phone lists what it
    /// finds with a glimpse of each; the Mac ranks them all and makes the material. Run where the phone runs, too.
    @Test(.enabled(if: runs > 0)) func threeHundredNotes() {
        let notes = Array(Self.library().prefix(300)), clock = ContinuousClock()
        func median(_ work: () -> Int) -> (Double, Int) {
            var times: [Double] = [], size = 0
            for _ in 0..<runs {
                let took = clock.measure { size = work() }
                times.append(Double(took.components.attoseconds) / 1e15 + Double(took.components.seconds) * 1e3)
            }
            return (times.sorted()[times.count / 2], size)
        }
        print("BENCH notes \(notes.count) words \(notes.reduce(0) { $0 + $1.wordCount }) runs \(runs)")
        for words in ["review", "Ilse", "Tobiah kiln deposit"] {
            let search = MeetingSearch(words)
            let (phone, found) = median { search.found(notes).count }
            let (ranked, _) = median { search.ranked(notes).count }
            let (mac, _) = median { Material.allMeetings(notes, question: words).text.count }
            print(String(format: "BENCH ms phone search %.1f (%d found)  Mac ranking %.1f  Mac question %.1f  %@", phone, found, ranked, mac, words))
        }
    }

    /// What the phone's Share writes for a two-hour note of about 18,000 words: made only when the person shares it, not
    /// each time the note's menu draws.
    @Test(.enabled(if: runs > 0)) func aTwoHourNoteShared() {
        let note = Self.library()[0], voices = Voices(names: note.names), clock = ContinuousClock()
        var times: [Double] = [], size = 0
        for _ in 0..<runs {
            let took = clock.measure { size = Material.shared(note, voices: voices).count }
            times.append(Double(took.components.attoseconds) / 1e15 + Double(took.components.seconds) * 1e3)
        }
        times.sort()
        print(String(format: "BENCH ms shared two hours median %.1f min %.1f max %.1f letters %d words %d", times[times.count / 2], times[0], times[times.count - 1], size, note.wordCount))
    }

    /// 990 half hours of about 4,500 words and ten two hours of about 18,000, newest first. Made of invented words, the same
    /// every time.
    static func library() -> [Note] {
        var random = Random(seed: 7)
        let syllables = ["ka", "lo", "mer", "vin", "ta", "sol", "dru", "pe", "nor", "ilo", "fen", "ba", "rui", "tes", "gal", "om"]
        let vocabulary = (0..<3_000).map { _ in (0..<(2 + random.next(3))).map { _ in syllables[random.next(syllables.count)] }.joined() }
        let common = ["the", "and", "we", "to", "of", "that", "it", "is", "for", "on", "with", "so", "I", "you", "next", "week"]
        func sentence() -> String {
            (0..<12).map { $0.isMultiple(of: 3) ? vocabulary[random.next(vocabulary.count)] : common[random.next(common.count)] }.joined(separator: " ") + "."
        }
        return (0..<1_000).map { index in
            var note = Note(kind: .notetaker, date: Date(timeIntervalSinceReferenceDate: 820_000_000 - Double(index) * 20_000))
            note.title = "\(vocabulary[index % vocabulary.count].capitalized) review"
            note.guests = ["Ilse Marent", "Tobiah Quell"].filter { _ in random.next(2) == 0 }
            note.summary = (0..<10).map { _ in sentence() }.joined(separator: " ")
            let words = index.isMultiple(of: 100) ? 18_000 : 4_500
            note.write((0..<(words / 120)).map { turn in Turn(who: turn.isMultiple(of: 2) ? "You" : "Them", sentences: (0..<10).map { _ in sentence() }) })
            return note
        }
    }

    /// A small generator that gives the same numbers for the same seed.
    struct Random {
        var state: UInt64
        init(seed: UInt64) { state = seed }
        mutating func next(_ below: Int) -> Int {
            state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
            return Int((state >> 33) % UInt64(below))
        }
    }
}
