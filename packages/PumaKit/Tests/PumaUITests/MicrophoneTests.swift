import Foundation
import PumaCore
@testable import PumaUI
import Testing

@MainActor @Suite struct MicrophoneTests {
    /// Headphones are connected, and the card is there.
    private func asked(isUsed: Bool = true) async -> Bench {
        let bench = await Bench()
        bench.sounds.connect(Bench.headphones, isUsed: isUsed)
        #expect(await bench.settle { bench.app.island.card == Bench.microphoneCard })
        return bench
    }

    /// The app has read what macOS said last.
    private func told(_ bench: Bench) async { for _ in 0..<20 { try? await Task.sleep(for: .milliseconds(5)) } }

    @Test func switchUsesTheNewOne() async {
        let bench = await asked()
        bench.app.answer(NewMicrophone(Bench.headphones, before: "desk"), isYes: true)
        #expect(bench.app.preferences.microphone == "phones")
        #expect(bench.app.island.card == nil)
    }

    @Test func notSwitchingKeepsTheOneUsedBefore() async {
        let bench = await asked()
        bench.app.answer(NewMicrophone(Bench.headphones, before: "desk"), isYes: false)
        #expect(bench.app.preferences.microphone == "desk", "macOS went over to the headphones; Puma does not")
        #expect(bench.app.island.card == nil)
    }

    @Test func notSwitchingChangesNothingWhereMacOSDidNotEither() async {
        let bench = await asked(isUsed: false)
        bench.app.answer(NewMicrophone(Bench.headphones, before: "desk"), isYes: false)
        #expect(bench.app.preferences.microphone == nil)
    }

    @Test func notSwitchingHoldsWhenTheChosenOneIsAway() async {
        let bench = await Bench()
        bench.app.preferences.microphone = "away"
        bench.sounds.connect(Bench.headphones, isUsed: true)
        #expect(await bench.settle { bench.app.island.card == Bench.microphoneCard })
        bench.app.answer(NewMicrophone(Bench.headphones, before: "desk"), isYes: false)
        #expect(bench.app.preferences.microphone == "desk", "without it Puma follows macOS, which went over to the headphones")
    }

    @Test func itGoesAwayByItselfButNotUnderThePointer() async {
        let bench = await Bench(), island = bench.app.island
        island.secondsToAnswer = 0.05
        island.point(isInside: true)
        bench.sounds.connect(Bench.headphones, isUsed: true)
        #expect(await bench.settle { island.card != nil })
        try? await Task.sleep(for: .milliseconds(300))
        #expect(island.card == Bench.microphoneCard)
        island.point(isInside: false)
        #expect(await bench.settle { island.card == nil })
        #expect(bench.app.preferences.microphone == nil)
    }

    @Test func theCrossChangesNothing() async {
        let bench = await asked()
        bench.app.island.closeCard()
        #expect(bench.app.preferences.microphone == nil)
    }

    @Test func theCardGoesWithTheMicrophone() async {
        let bench = await asked()
        bench.sounds.disconnect("phones")
        #expect(await bench.settle { bench.app.island.card == nil })
    }

    @Test func theChosenOneIsNotAskedAbout() async {
        let bench = await Bench()
        bench.app.preferences.microphone = "phones"
        bench.sounds.connect(Bench.headphones, isUsed: true)
        await told(bench)
        #expect(bench.app.island.card == nil)
    }

    @Test func nothingIsAskedDuringARecording() async {
        let bench = await Bench()
        bench.app.dictation.begin()
        bench.sounds.connect(Bench.headphones, isUsed: true)
        await told(bench)
        #expect(bench.app.recorder.mode == .dictating && bench.app.island.card == nil)
    }

    @Test func aCallIsStillOffered() async {
        let bench = await asked()
        bench.app.callStarted()
        #expect(bench.app.island.card == .call(.init(title: "Meeting detected", when: "Now")))
    }
}
