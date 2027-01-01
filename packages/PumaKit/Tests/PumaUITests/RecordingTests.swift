import Foundation
import PumaCore
import PumaMocks
@testable import PumaUI
import Testing

@MainActor @Suite struct DictationTests {
    @Test func whatIsSaidIsTypedAndKept() async {
        let bench = await Bench()
        bench.app.dictation.begin()
        #expect(bench.app.island.wings == .dictating)
        #expect(bench.keys.escape != nil)
        bench.app.dictation.finish()
        #expect(bench.app.island.wings == .working)
        #expect(await bench.settle { bench.typer.typed.count == 1 })
        #expect(bench.typer.typed == [bench.store.all().first?.text])
        #expect(bench.keys.escape == nil)
    }

    @Test func escapeDropsIt() async {
        let bench = await Bench()
        bench.app.dictation.begin()
        bench.keys.escape?()
        #expect(bench.app.recorder.mode == .idle)
        #expect(bench.store.notes.isEmpty)
        #expect(bench.sounds.sources[.room]?.isOn == false)
    }

    @Test func whereItCannotPasteAWarningTurnsPastingOn() async {
        let bench = await Bench(canType: false)
        bench.app.dictation.begin()
        bench.app.dictation.finish()
        #expect(await bench.settle { bench.app.toasts.front != nil })
        let toast = bench.app.toasts.front
        #expect(toast?.tone == .warning && toast?.title == "Puma can't paste yet" && toast?.line == "Your words are on the clipboard.")
        #expect(toast?.action?.name == "Turn on" && toast?.isSticky == true && bench.app.island.card == nil && !bench.app.canPaste)
        if let toast { bench.app.toasts.act(on: toast) }
        #expect(bench.access.panes == [.accessibility] && bench.app.toasts.all.isEmpty)
    }

    @Test func whereItPastesItSaysNothing() async {
        let bench = await Bench()
        bench.app.dictation.begin()
        bench.app.dictation.finish()
        #expect(await bench.settle { bench.typer.typed.count == 1 })
        #expect(bench.app.toasts.all.isEmpty && bench.app.island.card == nil)
    }

    /// Turned on in System Settings: seen when the person comes back, and the warning goes.
    @Test func pastingTurnedOnIsSeenOnComingBack() async {
        let bench = await Bench(canType: false)
        bench.app.dictation.askToPaste()
        bench.access.canPaste = true
        bench.app.lookAgain()
        #expect(bench.app.canPaste && bench.app.toasts.all.isEmpty)
    }

    @Test func aLanguageThatIsNotChosenIsOffered() async {
        let bench = await Bench(speech: ScriptedSpeech("Domani abbiamo una riunione.", language: "it", otherLanguage: "it"))
        bench.app.dictation.begin()
        bench.app.dictation.finish()
        #expect(await bench.settle { bench.app.island.card == .question(.add(language: "it")) })
        #expect(bench.app.preferences.lastLanguage == "en")
        bench.app.answer(.add(language: "it"), isYes: true)
        #expect(bench.app.preferences.languages == ["en", "es", "nl", "it"])
    }

    @Test func theKeyStartsAndFinishes() async {
        let bench = await Bench()
        bench.keys.actions?.dictateDown()
        #expect(bench.app.recorder.mode == .dictating)
        bench.keys.actions?.dictateUp()
        #expect(bench.app.recorder.mode == .dictating, "a tap keeps dictating")
        bench.keys.actions?.dictateDown()
        bench.keys.actions?.dictateUp()
        #expect(bench.app.recorder.mode == .finishing)
    }

    /// Settings opens only when the person presses Turn on, never by itself.
    @Test func aMicrophoneThatIsOffIsTurnedOnWhenThePersonAsks() async {
        let bench = await Bench(microphone: .denied)
        bench.app.dictation.begin()
        let toast = bench.app.toasts.front
        #expect(bench.app.recorder.mode == .idle && bench.access.panes.isEmpty)
        #expect(toast?.tone == .warning && toast?.title == "Puma can't use the microphone" && toast?.action?.name == "Turn on" && toast?.isSticky == true)
        if let toast { bench.app.toasts.act(on: toast) }
        #expect(bench.access.panes == [.microphone] && bench.app.toasts.all.isEmpty)
    }
}

@MainActor @Suite struct NotetakerTests {
    @Test func aMeetingIsRecordedFromBothSidesAndKept() async {
        let bench = await Bench()
        bench.app.notetaker.begin()
        #expect(bench.app.recorder.sides == [.room, .call])
        #expect(bench.app.meeting.phase == .recording)
        #expect(bench.app.windows.isShown(.meeting))
        #expect(bench.store.notes.isEmpty)
        bench.app.meeting.edit(thoughts: "Ask Anna")
        bench.app.notetaker.stop()
        #expect(bench.app.meeting.step == .transcript)
        #expect(bench.app.island.card == .stopped)
        #expect(await bench.settle { bench.app.meeting.phase == .done })
        #expect(bench.store.all().first?.thoughts == "Ask Anna")
        #expect(bench.store.all().first?.text.isEmpty == false)
    }

    @Test func theNoteShowsBeforeItsSpeakers() async {
        let gate = Gate(), bench = await Bench(voices: [VoiceStretch(id: "A", start: 0, end: 60)], voicesWait: gate)
        bench.app.notetaker.begin()
        for _ in 0..<3 { bench.sounds.sources[.room]?.play() }
        bench.app.notetaker.stop()
        #expect(await bench.settle { bench.app.meeting.phase == .done })
        #expect(bench.app.meeting.step == .speakers, "the speakers are still being told apart")
        #expect(bench.store.all().first?.text.contains("Thursday") == true)
        await gate.open()
        #expect(await bench.settle { bench.app.meeting.step == nil })
        #expect(bench.voices.heard == [3 * Sound.rate / 10, 0], "each side's ear heard its own sound while it recorded")
        #expect(bench.voices.wholeSorts == 0, "at the end it only joined what the ears heard")
    }

    @Test func aResumedMeetingJoinsWhatItsEarsHeard() async {
        let bench = await Bench(voices: [VoiceStretch(id: "A", start: 0, end: 60)])
        _ = await bench.meet()
        bench.app.notetaker.resume()
        bench.app.notetaker.stop()
        #expect(await bench.settle { bench.app.meeting.phase == .done && bench.app.meeting.step == nil })
        #expect(bench.voices.wholeSorts == 0, "no sound is kept to tell apart again")
        #expect(bench.voices.joins.last?.count == 2, "the ears of both parts, one after the other")
    }

    @Test func onlyTheRoomWhenCallsAreNotHeard() async {
        let bench = await Bench()
        bench.app.preferences.hearsMac = false
        bench.app.notetaker.begin()
        #expect(bench.app.recorder.sides == [.room])
    }

    @Test func dictationIsRefusedWhileItRuns() async {
        let bench = await Bench()
        bench.app.notetaker.begin()
        bench.app.dictation.begin()
        #expect(bench.app.recorder.mode == .noting)
        #expect(bench.app.toasts.all.isEmpty, "the pill already says it records")
    }

    @Test func resumeGoesOnWithTheSameNote() async {
        let bench = await Bench()
        let note = await bench.meet()
        bench.app.notetaker.resume()
        #expect(bench.app.meeting.id == note?.id)
        #expect(!bench.app.meeting.turns.isEmpty)
        bench.app.notetaker.stop()
        #expect(await bench.settle { bench.app.meeting.phase == .done })
        #expect(bench.store.notes.count == 1)
        #expect((bench.store.all().first?.seconds ?? 0) == 2 * (note?.seconds ?? 1))
    }

    @Test func aFewWordsAreAskedAbout() async {
        let bench = await Bench(speech: ScriptedSpeech("Oh wait."))
        let note = await bench.meet()
        let question = IslandModel.Question.keep(note?.id ?? UUID())
        #expect(bench.app.island.card == .question(question))
        bench.app.answer(question, isYes: false)
        #expect(bench.store.notes.isEmpty)
        #expect(bench.store.trash.count == 1)
        #expect(!bench.app.windows.isShown(.meeting))
    }

    @Test func silenceLeavesNoNote() async {
        let bench = await Bench(speech: ScriptedSpeech(""))
        #expect(await bench.meet() == nil)
        #expect(bench.app.toasts.front?.title == "No speech heard" && bench.app.toasts.front?.line == "Nothing was saved.")
    }

    @Test func aLostMicrophoneKeepsWhatWasSaid() async {
        let bench = await Bench()
        bench.app.notetaker.begin()
        bench.sounds.sources[.room]?.lose()
        #expect(await bench.settle { bench.store.notes.count == 1 })
    }

    @Test func quittingWritesTheNoteDown() async {
        let bench = await Bench()
        bench.app.notetaker.begin()
        await bench.app.finishRecording()
        #expect(bench.store.notes.count == 1)
    }

    @Test func theNoteIsNamedAfterTheMeetingInTheCalendar() async {
        let bench = await Bench()
        bench.calendar.show([MeetingEvent(id: "a", title: "Weekly", start: Date(), end: Date().addingTimeInterval(900), guests: ["Anna Smit"])])
        let note = await bench.meet()
        #expect(note?.title == "Weekly")
        #expect(note?.guests == ["Anna Smit"])
    }
}
