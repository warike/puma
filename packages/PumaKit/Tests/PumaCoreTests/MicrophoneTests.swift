import Foundation
import PumaCore
import Testing

@Suite struct MicrophoneDetectorTests {
    private let desk = MicrophoneChoice(id: "desk", name: "Desk microphone", link: .none)
    private let phones = MicrophoneChoice(id: "phones", name: "Studio headphones", link: .bluetooth)
    private let start = ContinuousClock.now

    /// Looks at each of `moments`: when, what is there, and which one macOS uses.
    private func look(_ moments: [(seconds: Double, all: [MicrophoneChoice], used: String?)]) -> [NewMicrophone] {
        var detector = MicrophoneDetector()
        return moments.compactMap { detector.look(at: Microphones(all: $0.all, used: $0.used), at: start + .seconds($0.seconds)) }
    }

    @Test func whatIsThereAtTheStartIsNotNew() { #expect(look([(0, [desk, phones], "phones"), (1, [desk, phones], "desk")]).isEmpty) }

    @Test func headphonesAreNoticedOnce() {
        #expect(look([(0, [desk], "desk"), (5, [desk, phones], "desk"), (6, [desk, phones], "phones")]) == [NewMicrophone(phones, before: "desk")])
    }

    @Test func theOneBeforeIsKnownWhicheverWayMacOSTellsIt() {
        #expect(look([(0, [desk], "desk"), (5, [desk, phones], "phones")]) == [NewMicrophone(phones, before: "desk")])
        #expect(look([(0, [desk], "desk"), (5, [desk], "phones"), (5, [desk, phones], "phones")]) == [NewMicrophone(phones, before: "desk")])
    }

    @Test func oneThatComesStraightBackIsNotNew() {
        let away = { (seconds: Double) in look([(0, [desk, phones], "phones"), (5, [desk], "desk"), (5 + seconds, [desk, phones], "phones")]) }
        #expect(away(59).isEmpty)
        #expect(away(60) == [NewMicrophone(phones, before: "desk")])
    }

    @Test func aPhoneNearbyIsNotAskedAbout() {
        let phone = MicrophoneChoice(id: "phone", name: "Phone microphone", link: .none)
        #expect(look([(0, [desk], "desk"), (5, [desk, phone], "desk")]).isEmpty)
    }
}

/// The only check of the aggregate macOS makes for this app: making a real one opens the microphone, which asks the
/// person at the Mac (`test-no-mic`).
@Suite struct PickableMicrophoneTests {
    private let app: Int32 = 4_242
    private let desk = MicrophoneChoice(id: "desk", name: "Desk microphone")
    private let band = MicrophoneChoice(id: "band-aggregate", name: "Band mix")
    private let loopback = MicrophoneChoice(id: "loopback", name: "Show loopback")

    private func pickable(_ inputs: [SoundInput]) -> [String] { MicrophoneChoice.pickable(inputs, app: app).map(\.id) }

    @Test func theAggregateMacOSMakesForThisAppIsNoMicrophone() {
        let own = MicrophoneChoice(id: "CADefaultDeviceAggregate-4242-5", name: "CADefaultDeviceAggregate-4242-5")
        #expect(pickable([SoundInput(desk), SoundInput(own, kind: .privateAggregate)]) == ["desk"])
        #expect(pickable([SoundInput(desk), SoundInput(own)]) == ["desk"])
        #expect(pickable([SoundInput(MicrophoneChoice(id: "CADefaultDeviceAggregate-4242-0", name: "CADefaultDeviceAggregate-4242-0"))]).isEmpty)
    }

    @Test func thisAppsOwnSoundOfTheMacIsNoMicrophone() {
        #expect(pickable([SoundInput(MicrophoneChoice(id: "5F0C2A1E", name: "Puma"), kind: .privateAggregate), SoundInput(desk)]) == ["desk"])
    }

    @Test func oneThatIsGoneIsNoMicrophone() { #expect(pickable([SoundInput(desk, kind: .gone), SoundInput(loopback)]) == ["loopback"]) }

    @Test func aPersonsOwnAggregateAndLoopbackStay() {
        let other = MicrophoneChoice(id: "CADefaultDeviceAggregate-777-1", name: "CADefaultDeviceAggregate-777-1")
        let inputs = [SoundInput(desk), SoundInput(band), SoundInput(loopback), SoundInput(other)]
        #expect(pickable(inputs) == ["desk", "band-aggregate", "loopback", "CADefaultDeviceAggregate-777-1"])
    }
}
