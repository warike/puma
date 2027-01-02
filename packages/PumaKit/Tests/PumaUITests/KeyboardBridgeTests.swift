import Foundation
import PumaCore
import PumaMocks
@testable import PumaUI
import Testing

/// ADR 0005, in the app: the keyboard's asks drive the Mac's own dictation, and a dictation ends with its keyboard.
@MainActor @Suite struct KeyboardBridgeTests {
    private func bridge(_ bench: Bench) -> (KeyboardBridge, HandKeyboard) {
        let line = HandKeyboard()
        return (KeyboardBridge(app: bench.app, line: line), line)
    }

    @Test func theMicStartsADictation() async {
        let bench = await Bench()
        let (bridge, line) = bridge(bench)
        let id = UUID()
        line.ask(KeyboardAsk(id: id, act: .start, isShowing: true, beat: Date()))
        #expect(bench.app.recorder.mode == .dictating)
        bridge.beat()
        guard case .listening(let heard, _, _, _) = line.answers.last else { Issue.record("no listening answer: \(line.answers)"); return }
        #expect(heard == id)
    }

    @Test func theTickPutsTheTextInOnceEvenWhenAskedTwice() async {
        let bench = await Bench()
        let (bridge, line) = bridge(bench)
        let id = UUID()
        line.ask(KeyboardAsk(id: id, act: .start, isShowing: true, beat: Date()))
        line.ask(KeyboardAsk(id: id, act: .finish, isShowing: true, beat: Date()))
        line.ask(KeyboardAsk(id: id, act: .finish, isShowing: true, beat: Date()))
        #expect(await bench.settle { bench.typer.typed.count == 1 })
        #expect(bench.store.all().count == 1)
        #expect(bench.app.recorder.mode == .idle)
        withExtendedLifetime(bridge) {}
    }

    @Test func theCrossThrowsItAway() async {
        let bench = await Bench()
        let (bridge, line) = bridge(bench)
        let id = UUID()
        line.ask(KeyboardAsk(id: id, act: .start, isShowing: true, beat: Date()))
        line.ask(KeyboardAsk(id: id, act: .cancel, isShowing: true, beat: Date()))
        #expect(bench.app.recorder.mode == .idle)
        #expect(bench.store.notes.isEmpty)
        #expect(bench.typer.typed.isEmpty)
        withExtendedLifetime(bridge) {}
    }

    @Test func aDictationEndsWithItsKeyboard() async {
        let bench = await Bench()
        let (bridge, line) = bridge(bench)
        let id = UUID()
        line.ask(KeyboardAsk(id: id, act: .start, isShowing: true, beat: Date()))
        line.ask(KeyboardAsk(id: id, act: .start, isShowing: false, beat: Date()))
        bridge.beat()
        #expect(bench.app.recorder.mode == .idle)
        #expect(bench.store.notes.isEmpty)
        #expect(bench.typer.typed.isEmpty)
    }

    @Test func aKeyboardThatStopsBeatingIsGone() async {
        let bench = await Bench()
        let (bridge, line) = bridge(bench)
        let now = Date()
        line.ask(KeyboardAsk(id: UUID(), act: .start, isShowing: true, beat: now))
        #expect(bench.app.recorder.mode == .dictating)
        bridge.beat(at: now.addingTimeInterval(6))
        #expect(bench.app.recorder.mode == .idle)
        #expect(bench.store.notes.isEmpty)
        guard case .ready = line.answers.last else { Issue.record("not ready after: \(line.answers)"); return }
    }

    @Test func aFinishWhoseBellWasMissedIsReadOnTheNextBeat() async {
        let bench = await Bench()
        let (bridge, line) = bridge(bench)
        let id = UUID()
        line.ask(KeyboardAsk(id: id, act: .start, isShowing: true, beat: Date()))
        line.write(KeyboardAsk(id: id, act: .finish, isShowing: true, beat: Date()))
        bridge.beat()
        #expect(await bench.settle { bench.typer.typed.count == 1 })
        #expect(line.finishing == id)
    }

    @Test func theCrossSaysReadyAtOnce() async {
        let bench = await Bench()
        let (bridge, line) = bridge(bench)
        let id = UUID()
        line.ask(KeyboardAsk(id: id, act: .start, isShowing: true, beat: Date()))
        line.ask(KeyboardAsk(id: id, act: .cancel, isShowing: true, beat: Date()))
        guard case .ready = line.answers.last else { Issue.record("still: \(line.answers)"); return }
        withExtendedLifetime(bridge) {}
    }

    @Test func nothingHeardSaysReadyAgain() async {
        let bench = await Bench(speech: ScriptedSpeech(""))
        let (bridge, line) = bridge(bench)
        let id = UUID()
        line.ask(KeyboardAsk(id: id, act: .start, isShowing: true, beat: Date()))
        line.ask(KeyboardAsk(id: id, act: .finish, isShowing: true, beat: Date()))
        #expect(await bench.settle { bench.app.recorder.mode == .idle })
        bridge.beat()
        #expect(line.finishing == nil)
        guard case .ready = line.answers.last else { Issue.record("still: \(line.answers)"); return }
    }

    @Test func aFinishBeingWrittenDownKeepsBeating() async {
        let bench = await Bench()
        let (bridge, line) = bridge(bench)
        let id = UUID()
        line.ask(KeyboardAsk(id: id, act: .start, isShowing: true, beat: Date()))
        line.ask(KeyboardAsk(id: id, act: .finish, isShowing: true, beat: Date()))
        #expect(bench.app.recorder.mode == .finishing)
        let said = line.answers.count
        bridge.beat()
        #expect(line.answers.count == said + 1)
        guard case .listening(let heard, _, _, _) = line.answers.last else { Issue.record("not listening: \(line.answers)"); return }
        #expect(heard == id)
    }

    @Test func aTextIsSaidAgainUntilItsKeyboardPutsItIn() async {
        let bench = await Bench()
        let (bridge, line) = bridge(bench)
        let id = UUID()
        line.ask(KeyboardAsk(id: id, act: .start, isShowing: true, beat: Date()))
        line.ask(KeyboardAsk(id: id, act: .finish, isShowing: true, beat: Date()))
        #expect(await bench.settle { bench.app.recorder.mode == .idle })
        line.answer(.text(id: id, "Move the design review."))
        // The keyboard beats while it waits, as it does every `Link.beat`: however long writing it down took.
        line.write(KeyboardAsk(id: id, act: .finish, isShowing: true, beat: Date()))
        let said = line.answers.count
        bridge.beat()
        #expect(line.answers.count == said + 1)
        #expect(line.answers.last == .text(id: id, "Move the design review."))
        line.ask(KeyboardAsk(id: id, act: .finish, isShowing: true, beat: Date(), inserted: id))
        bridge.beat()
        #expect(line.finishing == nil)
        guard case .ready = line.answers.last else { Issue.record("still: \(line.answers)"); return }
    }

    @Test func aLostMicrophoneStillBeatsAndFinishes() async {
        let bench = await Bench()
        let (bridge, line) = bridge(bench)
        let id = UUID()
        line.ask(KeyboardAsk(id: id, act: .start, isShowing: true, beat: Date()))
        bench.sounds.sources[.room]?.lose()
        let said = line.answers.count
        bridge.beat()
        #expect(line.answers.count == said + 1)
        #expect(line.finishing == id)
        guard case .listening(let heard, _, _, _) = line.answers.last else { Issue.record("not listening: \(line.answers)"); return }
        #expect(heard == id)
    }

    @Test func aLostMicrophoneWrittenBeforeTheBeatStillGoesToItsKeyboard() async {
        let bench = await Bench()
        let (bridge, line) = bridge(bench)
        let id = UUID()
        line.ask(KeyboardAsk(id: id, act: .start, isShowing: true, beat: Date()))
        bench.sounds.sources[.room]?.lose()
        // No beat: the recording is written down, and typed, before the bridge looks again.
        #expect(await bench.settle { bench.app.recorder.mode == .idle })
        #expect(line.finishing == id)
        withExtendedLifetime(bridge) {}
    }

    /// The microphone was not allowed, or would not open: the keyboard is not told Puma is ready, so a tap opens Puma.
    @Test func readyIsSaidOnlyWhileTheInputIsOn() async {
        let bench = await Bench()
        var isOn = false
        let line = HandKeyboard(), bridge = KeyboardBridge(app: bench.app, line: line, input: { isOn ? .on : .off })
        bridge.makeReady()
        bridge.beat()
        #expect(!line.answers.contains { if case .ready = $0 { true } else { false } })
        isOn = true
        bridge.beat()
        guard case .ready = line.answers.last else { Issue.record("not ready: \(line.answers)"); return }
    }

    /// Puma opens its microphone: the keyboard hears it is getting ready, and then ready once the input is on.
    @Test func anOpeningInputSaysGettingReady() async {
        let bench = await Bench()
        var input = PhoneInput.opening
        let line = HandKeyboard(), bridge = KeyboardBridge(app: bench.app, line: line, input: { input })
        bridge.makeReady()
        #expect(line.answers.last == .gettingReady)
        input = .on
        bridge.beat()
        guard case .ready = line.answers.last else { Issue.record("not ready: \(line.answers)"); return }
    }

    /// The microphone was refused, or did not open: the keyboard hears so at once, and stops saying "Getting ready…".
    @Test func aFailedInputClosesTheKeyboardsGettingReady() async {
        let bench = await Bench()
        var input = PhoneInput.opening
        let line = HandKeyboard(), bridge = KeyboardBridge(app: bench.app, line: line, input: { input })
        bridge.makeReady()
        #expect(line.answers.last == .gettingReady)
        input = .failed(.notAllowed)
        bridge.beat()
        #expect(line.answers.last == .closed(.noMicrophone))
    }

    @Test func theKeyboardIsToldTheMicrophonePumaHearsWith() async {
        let bench = await Bench()
        let line = HandKeyboard(), bridge = KeyboardBridge(app: bench.app, line: line, microphone: { "ACME Microphone" })
        let id = UUID()
        line.ask(KeyboardAsk(id: id, act: .start, isShowing: true, beat: Date()))
        guard case .listening(id, _, _, "ACME Microphone") = line.answers.last else { Issue.record("no microphone: \(line.answers)"); return }
        withExtendedLifetime(bridge) {}
    }

    /// The link is one state: the ask that is open, then done, and a start of a done ask changes nothing.
    @Test func theLinkMovesFromAskingToDone() async {
        let bench = await Bench()
        let (bridge, line) = bridge(bench)
        let id = UUID()
        bridge.makeReady()
        line.ask(KeyboardAsk(id: id, act: .start, isShowing: true, beat: Date()))
        #expect(bridge.state.asking == id)
        line.ask(KeyboardAsk(id: id, act: .cancel, isShowing: true, beat: Date()))
        guard case .done(id, _) = bridge.state else { Issue.record("not done: \(bridge.state)"); return }
        line.ask(KeyboardAsk(id: id, act: .start, isShowing: true, beat: Date()))
        #expect(bench.app.recorder.mode == .idle)
    }

    @Test func aBusyMicrophoneSaysSo() async {
        let bench = await Bench()
        let (bridge, line) = bridge(bench)
        bench.app.notetaker.begin()
        line.ask(KeyboardAsk(id: UUID(), act: .start, isShowing: true, beat: Date()))
        #expect(line.answers.last == .closed(.busy))
        #expect(bench.app.recorder.mode == .noting)
        withExtendedLifetime(bridge) {}
    }
}
