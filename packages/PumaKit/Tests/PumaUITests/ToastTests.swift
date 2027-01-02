import Foundation
import PumaCore
import PumaMocks
@testable import PumaUI
import Testing

/// The time of the toasts, in the test's hands: it moves only when the test moves it.
@MainActor private final class Hands {
    private(set) var now = ContinuousClock.now

    init(_ toasts: Toasts) { toasts.now = { self.now } }

    func move(_ seconds: Double) { now += .seconds(seconds) }
}

@MainActor @Suite struct ToastTests {
    /// VoiceOver says a toast once, though the other tab's stack or the sheet's shows it anew; a new one is said.
    @Test func voiceOverSaysEachToastOnce() async {
        let bench = await Bench(), toasts = bench.app.toasts
        toasts.show(.noSpeech)
        let first = toasts.front?.id ?? UUID()
        #expect(toasts.say(first))
        #expect(!toasts.say(first), "shown again in another stack, it is not said again")
        toasts.show(Toast(.success, "Copied"))
        #expect(toasts.say(toasts.front?.id ?? UUID()))
        #expect(!toasts.say(UUID()), "one that is not on show is not said")
    }

    @Test func oneGoesAfterFourAndAHalfSeconds() async {
        let bench = await Bench(), toasts = bench.app.toasts, hands = Hands(toasts)
        toasts.show(Toast(.success, "Copied"))
        hands.move(4.4)
        toasts.expire()
        #expect(toasts.front?.title == "Copied")
        hands.move(0.1)
        toasts.expire()
        #expect(toasts.all.isEmpty)
    }

    @Test func pointingHoldsTheTime() async {
        let bench = await Bench(), toasts = bench.app.toasts, hands = Hands(toasts)
        toasts.show(Toast(.success, "Copied"))
        toasts.hold(true)
        hands.move(60)
        toasts.expire()
        #expect(toasts.front?.title == "Copied", "held, it stays")
        toasts.hold(false)
        hands.move(4.4)
        toasts.expire()
        #expect(toasts.front?.title == "Copied", "the time runs on from where it stood: 4.5 s")
        hands.move(0.1)
        toasts.expire()
        #expect(toasts.all.isEmpty)
    }

    @Test func oneThatAsksThePersonToActStays() async {
        let bench = await Bench(canType: false), toasts = bench.app.toasts, hands = Hands(toasts)
        bench.app.dictation.askToPaste()
        hands.move(3_600)
        toasts.expire()
        #expect(toasts.front?.title == "Puma can't paste yet")
    }

    @Test func itStandsInTheWindowInFrontAndElseOnThePill() async {
        let bench = await Bench(), app = bench.app
        app.toasts.show(Toast(.success, "Copied"))
        #expect(app.island.panel == app.toasts.front.map { .toast($0) } && app.island.wings == .none)
        app.openLibrary()
        app.windows.didBecomeKey(.library)
        #expect(app.island.panel == .none, "never words beside the pill")
        app.windows.didResignKey(.library)
        #expect(app.island.panel == app.toasts.front.map { .toast($0) })
    }

    @Test func pointingAtThePillHoldsItsToast() async {
        let bench = await Bench(), app = bench.app
        app.toasts.show(Toast(.success, "Copied"))
        app.island.point(isInside: true)
        #expect(app.toasts.queue.isHeld)
    }

    @Test func theTimeRunsAgainWhenThePointerLeavesThePill() async {
        let bench = await Bench(), app = bench.app
        app.toasts.show(Toast(.success, "Copied"))
        app.island.point(isInside: true)
        app.island.point(isInside: false)
        #expect(await bench.settle { !app.toasts.queue.isHeld })
    }

    /// The pill that says it records stays; the toast stands with it.
    @Test func whileItRecordsThePillStaysWithTheToast() async {
        let bench = await Bench(), app = bench.app
        app.notetaker.begin()
        app.toasts.show(Toast(.plain, "No speech heard"))
        #expect(app.island.wings == .noting && app.island.panel == app.toasts.front.map { .toast($0) })
    }

    @Test func theWarningAboutTheCallGoesWithTheNotetaker() async {
        let bench = await Bench(), app = bench.app
        app.notetaker.begin()
        app.toasts.show(.deafToCall {})
        app.notetaker.stop()
        #expect(!app.toasts.all.contains { $0.title == Toast.deafToCallTitle })
    }

    @Test func theWarningAboutTheMicrophoneGoesOnceItRecords() async {
        let bench = await Bench(), app = bench.app
        app.toasts.show(.noMicrophone {})
        app.dictation.begin()
        #expect(app.recorder.mode == .dictating && !app.toasts.all.contains { $0.title == Toast.noMicrophoneTitle })
    }

    /// An offer waits for an answer in its time; the toast stands again once it is gone.
    @Test func anOfferStandsOverIt() async {
        let bench = await Bench(), app = bench.app
        app.toasts.show(Toast(.plain, "No dictation yet"))
        app.island.show(.call(.init(title: "Planning", when: "Now")))
        #expect(app.island.panel == .card(.call(.init(title: "Planning", when: "Now"))))
        app.island.closeCard()
        #expect(app.island.panel == app.toasts.front.map { .toast($0) })
    }

    @Test func aModelThatDoesNotLoadIsSaidInPumasWordsWithTryAgain() async {
        let trouble = "The file “model.bin” couldn’t be opened."
        let bench = await Bench(speech: ScriptedSpeech("", trouble: trouble)), toast = bench.app.toasts.front
        #expect(toast?.tone == .danger && toast?.title == "The speech model didn't load" && toast?.line == "Nothing was recorded.")
        #expect(toast?.action?.name == "Try again" && toast?.isSticky == true)
        #expect(!bench.app.toasts.all.contains { $0.title.contains(trouble) || ($0.line ?? "").contains(trouble) })
    }

    @Test func theMicrophoneOnceAllowedSaysToPressAgain() async {
        let bench = await Bench(microphone: .notAsked)
        bench.app.dictation.begin()
        #expect(await bench.settle { bench.app.toasts.front != nil })
        #expect(bench.app.toasts.front?.tone == .success && bench.app.toasts.front?.title == "Microphone on")
    }

    @Test func whatThePillShowsIsNotSaidAgain() async {
        let bench = await Bench(), app = bench.app
        app.dictation.begin()
        app.notetaker.begin()
        #expect(app.recorder.mode == .dictating && app.toasts.all.isEmpty)
    }

    /// Its Move to Trash is greyed out, so nothing needs saying.
    @Test func theNoteBeingRecordedStays() async {
        let bench = await Bench(), app = bench.app
        app.notetaker.begin()
        let id = app.notes.draft?.id
        if let id { app.delete(id) }
        #expect(id != nil && app.notes.draft?.id == id && app.toasts.all.isEmpty)
    }

    @Test func theLastDictationIsCopiedWithASuccess() async {
        var dictation = Note(kind: .dictation)
        dictation.text = "Move the design review to Thursday."
        let bench = await Bench(notes: [dictation])
        bench.keys.actions?.down(.copyLast)
        #expect(bench.typer.copied == [dictation.text] && bench.app.toasts.front?.tone == .success && bench.app.toasts.front?.title == "Copied")
    }
}
