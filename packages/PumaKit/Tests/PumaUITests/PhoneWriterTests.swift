import Foundation
import PumaCore
import PumaMocks
@testable import PumaUI
import Testing

/// A fresh phone writes titles and summaries with the phone's own model, when it has one.
@MainActor @Suite struct PhoneWriterTests {
    @Test func aFreshPhoneChoosesAppleSModel() async {
        let bench = await Bench(writing: ScriptedWriting(ready: [.mac]))
        PhoneApp(app: bench.app, line: HandKeyboard()).start()
        #expect(bench.app.preferences.writer == .mac)
    }

    /// The keyboard can write to the shared folder only with Full Access: its first ask shows it has it.
    @Test func theFullAccessLineGoesOnceTheKeyboardTalks() async {
        let bench = await Bench()
        let line = HandKeyboard(), phone = PhoneApp(app: bench.app, line: line)
        phone.start()
        #expect(!phone.keyboardHasFullAccess)
        line.write(KeyboardAsk(id: UUID(), act: .start, isShowing: false, beat: Date()))
        phone.wake()
        #expect(phone.keyboardHasFullAccess)
    }

    /// A fresh install: opening Puma asks for nothing, the keyboard's mic, pressed on purpose, asks for the microphone
    /// and then turns it on, so the keyboard can start dictations.
    @Test func theKeyboardsMicAsksForTheMicrophone() async {
        let bench = await Bench(microphone: .notAsked)
        var keptOn = 0
        let phone = PhoneApp(app: bench.app, line: HandKeyboard(), keepOn: { _ in keptOn += 1 })
        phone.wake()
        #expect(bench.access.askedForMicrophone == 0)
        let before = keptOn
        await phone.openedByKeyboard()
        #expect(bench.access.askedForMicrophone == 1)
        #expect(keptOn > before)
    }

    /// Only the keyboard's own link, pressed on purpose, asks for the microphone; any other link just wakes Puma.
    @Test func onlyTheKeyboardsLinkAsksForTheMicrophone() async throws {
        let bench = await Bench(microphone: .notAsked)
        let phone = PhoneApp(app: bench.app, line: HandKeyboard())
        for other in ["puma://other", "puma://dictate/other", "puma://dictate?x=1"] {
            await phone.opened(try #require(URL(string: other)))
        }
        #expect(bench.access.askedForMicrophone == 0)
        await phone.opened(try #require(URL(string: "puma://dictate")))
        #expect(bench.access.askedForMicrophone == 1)
    }

    /// The input opens off the main thread: the keyboard hears that Puma is ready as soon as it is on, not a beat later,
    /// and never from inside the move.
    @Test func theKeyboardHearsReadyAsSoonAsTheInputIsOn() async {
        let bench = await Bench()
        var input = PhoneInput.opening
        let line = HandKeyboard(), phone = PhoneApp(app: bench.app, line: line, input: { input })
        phone.makeReady()
        #expect(!line.answers.contains { if case .ready = $0 { true } else { false } })
        input = .on
        let told = line.answers.count
        phone.inputMoved()
        // Not inside the move, which may run inside the keyboard's own start: the keyboard is told on the next turn.
        #expect(line.answers.count == told)
        await phone.telling?.value
        guard case .ready = line.answers.last else { Issue.record("not ready: \(line.answers)"); return }
    }

    @Test func withoutTheModelNoWriterIsChosen() async {
        let bench = await Bench(writing: ScriptedWriting(ready: []))
        PhoneApp(app: bench.app, line: HandKeyboard()).start()
        #expect(bench.app.preferences.writer == nil)
    }

    /// The mark on the keyboard's bar opens Puma on its notes: a note that was open closes.
    @Test func theMarksLinkOpensPumaOnItsNotes() async throws {
        let saved = Note(kind: .notetaker, date: Date().addingTimeInterval(-3_600))
        let bench = await Bench(notes: [saved]), phone = PhoneApp(app: bench.app, line: HandKeyboard())
        phone.read(saved)
        #expect(phone.reading != nil)
        await phone.opened(try #require(URL(string: PhoneApp.notesLink)))
        #expect(phone.reading == nil)
    }
}
