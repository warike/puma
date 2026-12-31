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
