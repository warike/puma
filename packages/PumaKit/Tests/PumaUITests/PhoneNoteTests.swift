import Foundation
import PumaCore
import PumaMocks
@testable import PumaUI
import Testing

/// The phone's search: every move it allows, and every move it refuses.
@Suite struct NoteSearchStageTests {
    typealias Stage = NoteSearch.Stage
    static let hit = NoteSearch.Hit(id: UUID(), glimpse: "…then pricing, if…")
    static let open: [Stage] = [.open(text: "", hits: [], answered: ""), .open(text: "pric", hits: [hit], answered: "pri"),
                                .open(text: "pricing", hits: [hit], answered: "pricing")]

    static let allowed: [Step<Stage, Stage.Move>] = [Step(.closed, .open, .open(text: "", hits: [], answered: ""))]
        + open.map { Step($0, .close, .closed) }
        // Words keep what was found until their own results come; no words are answered at once, with nothing.
        + [Step(open[2], .type("pricing p"), .open(text: "pricing p", hits: [hit], answered: "pricing")),
           Step(open[1], .type("  "), .open(text: "  ", hits: [], answered: "  ")),
           Step(open[1], .found([], for: "pric"), .open(text: "pric", hits: [], answered: "pric")),
           Step(open[2], .found([hit, hit], for: "pricing"), .open(text: "pricing", hits: [hit, hit], answered: "pricing"))]

    /// A closed search takes no words and no results, an open one is not opened again, and results for other words than
    /// those typed now come too late.
    static let refused: [Step<Stage, Stage.Move>] = [Step(.closed, .type("pricing"), nil), Step(.closed, .found([hit], for: ""), nil),
                                                     Step(.closed, .close, nil), Step(open[1], .found([hit], for: "pri"), nil)]
        + open.map { Step($0, .open, nil) }

    @Test(arguments: allowed) func anAllowedMoveLands(_ step: Step<Stage, Stage.Move>) { #expect(step.from.after(step.move) == step.to) }
    @Test(arguments: refused) func aRefusedMoveChangesNothing(_ step: Step<Stage, Stage.Move>) { #expect(step.from.after(step.move) == nil) }
}

/// The note and the search on the iPhone and the iPad, over the Mac's own models.
@MainActor @Suite struct PhoneNoteTests {
    /// What is typed is searched away from the main thread, with the Mac's search; each note found comes with its glimpse.
    @Test func typedWordsFindTheirNotes() async {
        let notes = Self.notes, search = NoteSearch { notes }
        search.open()
        #expect(search.isOpen && !search.hasWords)
        search.type("pricing")
        #expect(search.isLooking)
        await search.finding?.value
        #expect(search.hits.map(\.id) == MeetingSearch("pricing").found(notes).map(\.note.id))
        #expect(search.hits.first { $0.id == notes[0].id }?.glimpse == "…posters and pricing, if there is time…")
        search.close()
        #expect(!search.isOpen && search.hits.isEmpty)
    }

    /// Typing on, the results for the older words are dropped; the last words win, whichever search ends first.
    @Test func olderResultsAreDropped() async {
        let notes = Self.notes, search = NoteSearch { notes }
        search.open()
        search.type("pricing")
        let older = search.finding
        search.type("kiln")
        await older?.value
        await search.finding?.value
        #expect(search.text == "kiln" && !search.isLooking)
        #expect(search.hits.map(\.id) == [notes[2].id])
    }

    /// A note deleted while it shows among the results leaves them, and the count with it.
    @Test func aDeletedNoteLeavesTheResults() async {
        var notes = Self.notes
        let search = NoteSearch { notes }
        search.open()
        search.type("pricing")
        await search.finding?.value
        #expect(Set(search.found.map(\.id)) == [Self.notes[0].id, Self.notes[1].id])
        notes.removeFirst()
        #expect(search.found.map(\.id) == [Self.notes[1].id])
    }

    /// Words with nothing to search for stop the search that runs, and show the picture again.
    @Test func noWordsStopTheSearch() async {
        let notes = Self.notes, search = NoteSearch { notes }
        search.open()
        search.type("pricing")
        let running = search.finding
        search.type(" ")
        #expect(running?.isCancelled == true)
        #expect(!search.hasWords && search.hits.isEmpty && !search.isLooking)
    }

    /// The Notetaker lists and finds notes only: the dictations have their own tab.
    @Test func theNotetakerListsAndFindsNotesOnly() async {
        let bench = await Bench(notes: Self.notes), phone = PhoneApp(app: bench.app, line: HandKeyboard())
        #expect(Set(phone.days.flatMap(\.notes).map(\.id)) == [Self.notes[0].id, Self.notes[1].id])
        phone.search.open()
        phone.search.type("kiln")
        await phone.search.finding?.value
        #expect(phone.search.hits.isEmpty)
        #expect(!phone.search.isLooking)
    }

    /// Move to Trash in the note's menu: the note is gone, and its page with it.
    @Test func moveToTrashClosesTheNote() async {
        let bench = await Bench(notes: Self.notes), phone = PhoneApp(app: bench.app, line: HandKeyboard())
        phone.read(Self.notes[0])
        phone.delete(Self.notes[0].id)
        #expect(bench.app.notes.note(Self.notes[0].id) == nil)
        #expect(!phone.isReading)
    }

    /// The phone's summary page reads the Mac's: written, or missing with the trouble of the last try.
    @Test func theSummaryIsTheMacs() async {
        let bench = await Bench(notes: Self.notes)
        bench.app.open(Self.notes[1])
        #expect(bench.app.meeting.summaryStage == .written("The pricing page goes out on Tuesday."))
        bench.app.open(Self.notes[2])
        #expect(bench.app.meeting.summaryStage == .missing(trouble: nil))
    }

    /// A line of the search: its day, and the words around what was found.
    @Test func aFoundRowSaysWhereTheWordWas() {
        #expect(NoteRow.Stage.found(day: "Yesterday", glimpse: "…then pricing…").words == "Yesterday • “…then pricing…”")
        #expect(NoteRow.Stage.found(day: "Wed 30 Dec", glimpse: nil).words == "Wed 30 Dec")
        #expect(1_440.0.minutes == "24 min" && 10.0.minutes == "1 min")
    }

    /// Invented notes: a call about posters, a pricing review, and a dictation about the kiln.
    static let notes: [Note] = {
        var call = Note(kind: .notetaker), review = Note(kind: .notetaker), kiln = Note(kind: .dictation)
        call.title = "Call with the print shop"
        call.write([Turn(who: "Them", sentences: ["We talk about the paper for the posters and pricing, if there is time left."])])
        review.title = "Pricing page review"
        review.summary = "The pricing page goes out on Tuesday."
        review.write([Turn(who: "You", sentences: ["The page is nearly done."])])
        kiln.text = "Pay the kiln deposit before Friday."
        return [call, review, kiln]
    }()
}
