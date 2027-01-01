import Foundation
import PumaCore
import PumaMocks
@testable import PumaUI
import Testing

/// The writer reads only where there is something to read: a summary or an answer of a few words would be made up.
@MainActor @Suite struct NothingToReadTests {
    static let few = [Turn(who: "You", sentences: ["See you Friday."])]
    static let enough = [Turn(who: "You", sentences: ["The lantern order ships on Monday, the kiln deposit is due next week, and the gallery wants the new price list by Friday."])]

    static func note(_ turns: [Turn], title: String) -> Note {
        var note = Note(kind: .notetaker)
        note.title = title
        note.write(turns)
        return note
    }

    /// Claude, signed in already, is chosen and connected before anything is asked, so nothing waits for a writer.
    private func chooseClaude(on bench: Bench) async {
        bench.app.choose(.claude)
        #expect(await bench.settle { bench.app.preferences.writer == .claude })
    }

    /// Asks, lets an answer be written if one is, and says how often the writer was called.
    private func calls(asking talk: TalkModel, on bench: Bench) async -> Int {
        talk.ask("What did I promise?")
        #expect(await bench.settle { !talk.isBusy })
        return bench.writing.tasks.count
    }

    @Test func anEmptyLibraryIsNotAskedAbout() async {
        let bench = await Bench()
        await chooseClaude(on: bench)
        #expect(await calls(asking: bench.app.libraryTalk, on: bench) == 0)
    }

    @Test func aMeetingWhereNothingIsSaidIsNotAskedAbout() async {
        let bench = await Bench(speech: ScriptedSpeech(""))
        await chooseClaude(on: bench)
        bench.app.notetaker.begin()
        #expect(await calls(asking: bench.app.meetingTalk, on: bench) == 0)
        bench.app.notetaker.stop()
        _ = await bench.settle { bench.app.recorder.mode == .idle }
    }

    @Test func aNoteOfThreeWordsIsNeitherSummedUpNorAskedAbout() async {
        let short = Self.note(Self.few, title: "Hallway")
        let bench = await Bench(notes: [short])
        await chooseClaude(on: bench)
        bench.app.open(short, summarize: true)
        #expect(await bench.settle { bench.app.after.work.isEmpty })
        #expect(bench.writing.tasks.isEmpty)
        #expect(await calls(asking: bench.app.meetingTalk, on: bench) == 0)
        #expect(bench.store.all().first?.summary == nil)
    }

    @Test func aMeetingOfTwelveWordsGetsNoSummaryByItself() async {
        let bench = await Bench(speech: ScriptedSpeech("Send the lantern order on Monday and the price list on Friday."))
        await chooseClaude(on: bench)
        bench.app.notetaker.begin()
        bench.app.notetaker.stop()
        #expect(await bench.settle { bench.app.meeting.phase == .done })
        #expect(bench.app.meeting.step == nil, "no step of a summary shows")
        #expect(await bench.settle { bench.app.after.work.isEmpty })
        #expect(bench.writing.tasks.isEmpty)
    }

    /// Return and the arrow send the typed words, and only when there are some and something to read.
    @Test func theAskBarSendsOnlyAQuestion() {
        #expect(AskBar.question("  \n ", canAsk: true) == nil)
        #expect(AskBar.question("What did I promise?", canAsk: false) == nil)
        #expect(AskBar.question("  What did I promise? ", canAsk: true) == "What did I promise?")
    }

    @Test func aLibraryOfOnlyShortNotesIsNotAskedAbout() async {
        let bench = await Bench(notes: [Self.note(Self.few, title: "Hallway"), Self.note(Self.few, title: "Lift")])
        await chooseClaude(on: bench)
        #expect(await calls(asking: bench.app.libraryTalk, on: bench) == 0)
    }

    @Test func aRealNoteIsReadOnceAndTheShortOnesAreLeftOut() async {
        let real = Self.note(Self.enough, title: "Studio"), short = Self.note(Self.few, title: "Hallway")
        let bench = await Bench(notes: [real, short])
        await chooseClaude(on: bench)
        #expect(await calls(asking: bench.app.libraryTalk, on: bench) == 1)
        let sent = bench.writing.tasks.first?.task.material.text ?? ""
        #expect(sent.contains("Studio"))
        #expect(!sent.contains("Hallway"), "a note under the limit is sent with the others")
        bench.app.after.summarize(real.id)
        #expect(await bench.settle { bench.store.all().first { $0.id == real.id }?.summary != nil })
        #expect(bench.writing.tasks.count == 2)
    }

    /// Typed under My thoughts counts as much as said.
    @Test func typedThoughtsAreSomethingToRead() async {
        var typed = Self.note([], title: "Plans")
        typed.thoughts = "Ask whether the kiln deposit can wait until the gallery has paid for the lantern order and the new price list."
        let bench = await Bench(notes: [typed])
        await chooseClaude(on: bench)
        bench.app.after.summarize(typed.id)
        #expect(await bench.settle { bench.store.all().first?.summary != nil })
        #expect(bench.writing.tasks.count == 1)
    }
}
