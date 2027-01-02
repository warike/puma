import Foundation
import PumaCore
import Testing

/// Questions about many meetings: what is found and what is sent. Every meeting here is made up.
@Suite struct MeetingSearchTests {
    @Test func aDetailOnlyInATranscriptIsFound() {
        var notes = Self.filler(60, summary: 3_000)
        notes[45].write([Turn(who: "Them", sentences: ["The kiln deposit for the pottery class is 480 euros, paid in March."])])
        let text = Material.allMeetings(notes, question: "How much was the kiln deposit?").text
        #expect(text.count < 151_000)
        #expect(text.contains("480 euros"))
    }

    @Test func aCountingQuestionGetsALineForEveryMeeting() {
        var notes = Self.filler(300, summary: 1_000)
        for index in stride(from: 3, to: 300, by: 15) { notes[index].title = "Bakery standup" }
        let text = Material.allMeetings(notes, question: "How many bakery standups did I have?").text
        #expect(text.count < 151_000)
        #expect(notes.allSatisfy { text.contains(Material.line($0)) })
        #expect(text.components(separatedBy: "Bakery standup,").count - 1 >= 20)
    }

    @Test func whatFitsIsSentWhole() {
        let notes = Self.filler(3, summary: 200)
        let text = Material.allMeetings(notes, question: "What did I promise?").text
        #expect(notes.allSatisfy { text.contains("## \(Material.line($0))\n\($0.summary ?? "")") })
        #expect(text == Material.allMeetings(notes, question: "Something else entirely").text)
    }

    @Test func theRareTermRanksFirst() {
        var notes = (0..<20).map { index in
            Self.meeting(index, summary: "We talked about the budget for the garden and the budget for the roof.")
        }
        notes[12].summary = "The budget for the zeppelin ride was agreed."
        let ranked = MeetingSearch("What was the zeppelin budget?").ranked(notes)
        #expect(ranked.first?.id == notes[12].id)
    }

    @Test func aPassageComesWithItsNeighbour() {
        var note = Self.meeting(0, summary: "Planning.")
        note.write((0..<12).map { index in
            Turn(who: index.isMultiple(of: 2) ? "You" : "Them", sentences: [index == 7 ? "I promise to bring the trombone on Sunday." : "Filler line number \(index) about the weather."])
        })
        let passages = MeetingSearch("Who brings the trombone?").passages(of: note, count: 2)
        let joined = passages.joined(separator: "\n")
        #expect(joined.contains("trombone on Sunday"))
        #expect(joined.contains("number 6") || joined.contains("number 8"))
        #expect(!joined.contains("number 0 "))
    }

    @Test func wordStartsMatchInflectedForms() {
        var notes = Self.filler(10, summary: 100)
        notes[4].summary = "Résumés were invoicing slowly."
        let search = MeetingSearch("Which invoices and resume went out?")
        #expect(search.ranked(notes).first?.id == notes[4].id)
        #expect(MeetingSearch.terms("Invoices INVOICING Résumé") == ["invoi", "invoi", "resum"])
    }

    @Test func aQuestionThatMatchesNothingGetsTheNewest() {
        let notes = Self.filler(60, summary: 3_000)
        let text = Material.allMeetings(notes, question: "¿Qué prometí?").text
        #expect(text.contains(notes[0].summary ?? "-"))
        #expect(notes.allSatisfy { text.contains(Material.line($0)) })
    }

    @Test func meaningTakesTheLastFivePlaces() {
        let notes = Self.filler(60, summary: 3_000), question = "¿Cuándo viene el albañil a arreglar el techo?"
        let close = Dictionary(uniqueKeysWithValues: notes[40..<50].enumerated().map { ($1.id, Double($0) / 10) })
        let best = MeetingSearch(question).best(notes, count: 15, closeness: close)
        #expect(best.count == 15)
        #expect(best.prefix(10).map(\.id) == MeetingSearch(question).ranked(notes).prefix(10).map(\.id))
        #expect(best.suffix(5).map(\.id) == notes[45..<50].reversed().map(\.id))
        #expect(Material.allMeetings(notes, question: question, closeness: close).text.contains("plan 49."))
        #expect(!Material.allMeetings(notes, question: question).text.contains("plan 49."))
    }

    @Test func theSearchStaysQuick() {
        let notes = Self.filler(200, summary: 600, words: 1_500)
        let clock = ContinuousClock()
        let took = clock.measure { _ = Material.allMeetings(notes, question: "What did Ilse promise about the lantern order?") }
        #expect(took < .seconds(5))
    }

    /// The phone's search lists only the notes with a word of what was typed, the best first, and nothing for no words.
    @Test func theSearchFindsOnlyNotesWithTheWord() {
        var notes = Self.filler(12, summary: 100)
        notes[3].title = "Pricing page review"
        notes[7].write([Turn(who: "Them", sentences: ["First the posters, then pricing, if there is time."])])
        let found = MeetingSearch("pricing").found(notes)
        #expect(Set(found.map(\.note.id)) == [notes[3].id, notes[7].id])
        #expect(found.map(\.note.id) == MeetingSearch("pricing").ranked(notes).prefix(2).map(\.id))
        #expect(found.map(\.glimpse) == found.map { MeetingSearch("pricing").glimpse(of: $0.note) })
        #expect(MeetingSearch("zeppelin").found(notes).isEmpty)
        #expect(MeetingSearch("  ").found(notes).isEmpty)
    }

    /// A search that newer typing replaced stops between notes, and finds nothing.
    @Test func aCancelledSearchStops() async {
        let notes = Self.filler(60, summary: 1_000)
        let found = await Task {
            withUnsafeCurrentTask { $0?.cancel() }
            return MeetingSearch("plan").found(notes).count
        }.value
        #expect(found == 0)
        #expect(!MeetingSearch("plan").found(notes).isEmpty)
    }

    /// A result says where the word was said: a few words around it, cut with "…"; a note whose title alone has it, nothing.
    @Test func aGlimpseShowsTheWordsAroundIt() {
        var said = Self.meeting(0, summary: "The pricing page goes out on Tuesday.")
        said.write([Turn(who: "Them", sentences: ["We look at the posters first and then pricing, if there is time left today."])])
        var summed = Self.meeting(1, summary: "The pricing page goes out on Tuesday.")
        summed.write([Turn(who: "You", sentences: ["Nothing about money here."])])
        let titled = Self.meeting(2, summary: "Nothing here.")
        let search = MeetingSearch("Pricing")
        #expect(search.glimpse(of: said) == "…and then pricing, if there is time…")
        #expect(search.glimpse(of: summed) == "The pricing page goes out on…")
        #expect(MeetingSearch("meeting").glimpse(of: titled) == nil)
        // The word that opens a turn shows without the name of who said it.
        #expect(MeetingSearch("posters").glimpse(of: said) == "…at the posters first and then pricing,…")
        var opening = Self.meeting(3, summary: "Nothing here.")
        opening.write([Turn(who: "Them", sentences: ["Pricing comes last."])])
        #expect(search.glimpse(of: opening) == "Pricing comes last.")
    }

    // MARK: Invented meetings

    static func meeting(_ index: Int, summary: String) -> Note {
        var note = Note(kind: .notetaker, date: Date(timeIntervalSinceReferenceDate: 820_000_000 - Double(index) * 86_400))
        note.title = "Meeting \(index)"
        note.summary = summary
        return note
    }

    /// Meetings about nothing in particular, newest first, each with its own words so none is the same.
    static func filler(_ count: Int, summary: Int, words: Int = 40) -> [Note] {
        let pool = ["orchard", "ladder", "harbour", "ferry", "paint", "volunteers", "drawings", "supplier", "storm", "quarter"]
        return (0..<count).map { index in
            var note = meeting(index, summary: String(String(repeating: "Notes on the \(pool[index % pool.count]) plan \(index). ", count: summary / 30).prefix(summary)))
            let said = (0..<(words / 10)).map { line in "We checked the \(pool[(index + line) % pool.count]) list once more, line \(line)." }
            note.write([Turn(who: "Them", sentences: said)])
            return note
        }
    }
}
