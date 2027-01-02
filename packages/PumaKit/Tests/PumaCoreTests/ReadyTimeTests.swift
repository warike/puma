import Foundation
import PumaCore
import Testing

/// How long Puma stays ready, as chosen in Settings, and how the phone's session holds the microphone for each use.
@Suite struct ReadyTimeTests {
    private let now = Date(timeIntervalSinceReferenceDate: 1_000)

    @Test func eachChoiceHasItsNameInSettings() {
        #expect(ReadyTime.allCases.map(\.name) == ["For one dictation", "5 minutes", "15 minutes", "1 hour", "Until I stop it"])
    }

    @Test func afterADictationPumaStaysReadyForTheTimeChosen() {
        let ends = ReadyTime.allCases.map { $0.untilAfterDictation(at: now) }
        #expect(Array(ends.prefix(4)) == [0, 300, 900, 3_600].map { .at(now.addingTimeInterval($0)) })
        #expect(ReadyTime.untilStopped.untilAfterDictation(at: now) == .noEnd)
    }

    /// At once still waits for the one dictation it was made ready for, at most `Link.ready`.
    @Test func aPressMakesItReadyForTheTimeChosenAndAtOnceForOneDictation() {
        #expect(ReadyTime.oneDictation.untilAfterPress(at: now) == .at(now.addingTimeInterval(Link.ready)))
        #expect(ReadyTime.fifteenMinutes.untilAfterPress(at: now) == .at(now.addingTimeInterval(900)))
        #expect(ReadyTime.untilStopped.untilAfterPress(at: now) == .noEnd)
    }

    /// "Until I stop it" is its own end, no far-off date: always still ready, and later than any time.
    @Test func noEndIsItsOwnStateLaterThanAnyTime() {
        #expect(ReadyEnd.noEnd.isAfter(.distantFuture))
        #expect(ReadyEnd.at(now).isAfter(now.addingTimeInterval(-1)))
        #expect(!ReadyEnd.at(now).isAfter(now))
        #expect(ReadyEnd.at(.distantFuture) < .noEnd)
        #expect(max(ReadyEnd.at(now), .at(now.addingTimeInterval(60))) == .at(now.addingTimeInterval(60)))
        #expect(max(ReadyEnd.noEnd, .at(now)) == .noEnd)
    }

    /// Only ready, the session holds the phone's own microphone, without the call link that turns a headset to call
    /// quality: a headset keeps its full sound.
    @Test func onlyReadyHoldsTheBuiltInMicrophoneWithoutTheCallLink() {
        let session = InputSession(for: .ready)
        #expect(session.category == .recordsAndPlays)
        #expect(session.options == [.mixesWithOthers, .speakerByDefault, .headsetSound])
        #expect(!session.options.contains(.headsetMicrophone))
        #expect(session.prefersBuiltInMicrophone)
    }

    @Test func aRecordingKeepsToTheBuiltInMicrophoneByDefault() {
        #expect(InputSession(for: .recording(builtIn: true)) == InputSession(for: .ready))
    }

    @Test func aRecordingTakesTheHeadsetsMicrophoneOnlyWhenChosen() {
        let session = InputSession(for: .recording(builtIn: false))
        #expect(session.category == .recordsAndPlays)
        #expect(session.options == [.mixesWithOthers, .speakerByDefault, .headsetMicrophone])
        #expect(!session.prefersBuiltInMicrophone)
    }

    @Test func aFileOnlyPlaysSilence() {
        let session = InputSession(for: .file)
        #expect(session.category == .playsOnly)
        #expect(session.options == [.mixesWithOthers])
    }
}
