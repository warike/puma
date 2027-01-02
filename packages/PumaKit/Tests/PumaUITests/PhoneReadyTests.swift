import Foundation
import PumaCore
import PumaMocks
@testable import PumaUI
import Testing

/// Only the Dictation page's round button and the keyboard's own link make Puma ready: opening Puma never lights the
/// microphone mark.
@MainActor @Suite struct PhoneReadyTests {
    private func isReady(_ line: HandKeyboard) -> Bool { line.answers.contains { if case .ready = $0 { true } else { false } } }

    @Test func openingPumaMakesNothingReady() async throws {
        let bench = await Bench()
        var keptOn: [ReadyEnd] = []
        let line = HandKeyboard(), phone = PhoneApp(app: bench.app, line: line, keepOn: { keptOn.append($0) })
        phone.start()
        phone.wake()
        await phone.opened(try #require(URL(string: "puma://other")))
        #expect(keptOn.isEmpty)
        #expect(!isReady(line))
        #expect(phone.readyUntil == nil)
    }

    @Test func theRoundButtonMakesPumaReadyForTheTimeChosen() async {
        let bench = await Bench()
        bench.app.preferences.readyTime = .fifteenMinutes
        var keptOn: [ReadyEnd] = []
        let line = HandKeyboard(), phone = PhoneApp(app: bench.app, line: line, keepOn: { keptOn.append($0) })
        phone.start()
        let before = Date()
        phone.makeReady()
        guard case .at(let until) = phone.readyUntil else { Issue.record("not ready until a time"); return }
        #expect(keptOn == [.at(until)])
        #expect(until.timeIntervalSince(before) >= 900)
        #expect(until.timeIntervalSince(before) < 901)
        #expect(isReady(line))
    }

    @Test func theKeyboardsLinkMakesPumaReady() async throws {
        let bench = await Bench()
        var keptOn: [ReadyEnd] = []
        let line = HandKeyboard(), phone = PhoneApp(app: bench.app, line: line, keepOn: { keptOn.append($0) })
        await phone.opened(try #require(URL(string: PhoneApp.keyboardsLink)))
        #expect(keptOn.count == 1)
        #expect(isReady(line))
    }

    /// The round button, pressed on purpose, asks for the microphone that was never asked for, then turns it on.
    @Test func theRoundButtonAsksForTheMicrophone() async {
        let bench = await Bench(microphone: .notAsked)
        var keptOn = 0
        let phone = PhoneApp(app: bench.app, line: HandKeyboard(), keepOn: { _ in keptOn += 1 })
        phone.start()
        #expect(bench.access.askedForMicrophone == 0)
        phone.makeReady()
        await phone.asking?.value
        #expect(bench.access.askedForMicrophone == 1)
        #expect(keptOn == 2)
    }

    /// The microphone was refused before: the round button opens Settings, where it is allowed, and makes nothing ready.
    @Test func aRefusedMicrophoneOpensSettings() async {
        let bench = await Bench(microphone: .denied)
        var keptOn = 0
        let line = HandKeyboard(), phone = PhoneApp(app: bench.app, line: line, keepOn: { _ in keptOn += 1 })
        phone.makeReady()
        #expect(bench.access.panes == [.microphone])
        #expect(keptOn == 0)
        #expect(!isReady(line))
    }

    /// Ending when Puma is not ready says nothing to the keyboard; ending during a dictation lets the dictation go on.
    @Test func endingTheReadyTimeLeavesADictationAlone() async {
        let bench = await Bench()
        let line = HandKeyboard(), phone = PhoneApp(app: bench.app, line: line)
        phone.endReady()
        #expect(line.answers.isEmpty)
        phone.makeReady()
        let id = UUID()
        line.ask(KeyboardAsk(id: id, act: .start, isShowing: true, beat: Date()))
        phone.endReady()
        #expect(bench.app.recorder.mode == .dictating)
        #expect(!line.answers.contains(.closed(.timedOut)))
        guard case .listening(let heard, _, _) = line.answers.last else { Issue.record("not listening: \(line.answers)"); return }
        #expect(heard == id)
    }

    /// The black bar shows only while the input is on, as the keyboard is told; a press on it ends the ready time.
    @Test func theReadyBarShowsWhileTheInputIsOnAndEndsWhenPressed() async {
        let bench = await Bench()
        var input = PhoneInput.opening, keptOn: [ReadyEnd] = []
        let line = HandKeyboard(), phone = PhoneApp(app: bench.app, line: line, keepOn: { keptOn.append($0) }, input: { input })
        phone.makeReady()
        #expect(phone.readyUntil == nil)
        input = .on
        phone.inputMoved()
        await phone.telling?.value
        #expect(phone.readyUntil != nil)
        phone.endReady()
        #expect(phone.readyUntil == nil)
        #expect(line.answers.last == .closed(.timedOut))
        #expect(keptOn.count == 2)
        #expect(!(keptOn.last ?? .noEnd).isAfter(Date()))
    }

    /// Five minutes left say 5; a minute and a half, 2; twenty seconds, 1; Until I stop it, no minutes.
    @Test func theBarCountsTheMinutesLeft() {
        let now = Date()
        #expect(ReadyBar.minutes(until: .at(now.addingTimeInterval(300)), at: now) == 5)
        #expect(ReadyBar.minutes(until: .at(now.addingTimeInterval(90)), at: now) == 2)
        #expect(ReadyBar.minutes(until: .at(now.addingTimeInterval(20)), at: now) == 1)
        #expect(ReadyBar.minutes(until: .noEnd, at: now) == nil)
    }

    /// The keyboard's mark says the clock time the ready time ends at, and with no end only "Ready".
    @Test func theKeyboardsMarkSaysTheEndOrOnlyReady() {
        let end = Date(timeIntervalSinceReferenceDate: 820_000_000)
        #expect(ReadyMark.words(.at(end)) == "Ready until \(end.time)")
        #expect(ReadyMark.words(.noEnd) == "Ready")
    }

    /// Made ready at a time off the minute, with 5 minutes chosen: the bar says 5 at once, and 4 a minute later, as the
    /// timeline hands it its dates.
    @Test func fiveMinutesChosenReadFive() {
        let now = Date(timeIntervalSinceReferenceDate: 820_000_030), until = now.addingTimeInterval(300)
        func shown(at date: Date) -> Int? {
            ReadyBar.schedule(until: until).entries(from: date, mode: .normal).first { _ in true }.flatMap { ReadyBar.minutes(until: .at(until), at: $0) }
        }
        #expect(shown(at: now) == 5)
        #expect(shown(at: now.addingTimeInterval(61)) == 4)
        #expect(shown(at: now.addingTimeInterval(299)) == 1)
    }

    /// At once: after a dictation Puma is no longer ready; Never: it stays ready.
    @Test func afterADictationTheReadyTimeFollowsTheChoice() async {
        for (choice, staysReady) in [(ReadyTime.oneDictation, false), (.untilStopped, true)] {
            let bench = await Bench()
            bench.app.preferences.readyTime = choice
            let line = HandKeyboard(), bridge = KeyboardBridge(app: bench.app, line: line)
            let id = UUID()
            line.ask(KeyboardAsk(id: id, act: .start, isShowing: true, beat: Date()))
            line.ask(KeyboardAsk(id: id, act: .cancel, isShowing: true, beat: Date()))
            #expect(bridge.readyUntil.isAfter(Date()) == staysReady, "\(choice)")
            #expect(bridge.readyUntil == .noEnd || !staysReady)
        }
    }

    @Test func theSearchKeepsTheDictationsWithTheWords() async {
        let said = ["Buy oat milk and lemons", "Move the review to Thursday"].map { words in
            var note = Note(kind: .dictation)
            note.text = words
            return note
        }
        let bench = await Bench(notes: said)
        let phone = PhoneApp(app: bench.app, line: HandKeyboard())
        #expect(phone.dictationDays.flatMap(\.notes).count == 2)
        phone.searchDictations(true)
        phone.typeSearch("   ")
        #expect(!phone.searchesWords)
        #expect(phone.dictationDays.flatMap(\.notes).count == 2)
        phone.typeSearch("lemons")
        #expect(phone.searchesWords)
        #expect(phone.dictationDays.flatMap(\.notes).map(\.text) == ["Buy oat milk and lemons"])
        phone.searchDictations(false)
        #expect(phone.dictationSearch == nil)
        #expect(phone.dictationDays.flatMap(\.notes).count == 2)
    }

    @Test func settingsOpenOverTheDictationPageAndClose() async {
        let bench = await Bench()
        let phone = PhoneApp(app: bench.app, line: HandKeyboard())
        phone.showSettings(true, over: .dictation)
        #expect(phone.settingsOver == .dictation)
        phone.showSettings(false, over: .notetaker)
        #expect(phone.settingsOver == .dictation)
        phone.showSettings(false, over: .dictation)
        #expect(phone.settingsOver == nil)
    }

    /// A fresh phone: 5 minutes, and dictations on the phone's own microphone.
    @Test func theSettingsStartAtFiveMinutesAndTheBuiltInMicrophone() async {
        let bench = await Bench()
        #expect(bench.app.preferences.readyTime == .fiveMinutes)
        #expect(bench.app.preferences.builtInMicrophone)
    }
}
