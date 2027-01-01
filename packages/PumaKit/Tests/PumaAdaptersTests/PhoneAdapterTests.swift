import Foundation
@testable import PumaAdapters
import PumaCore
import PumaMocks
import Testing

/// The parts of the phone's app that are not the Mac's: what it does not have says so, and a recording can be the microphone.
@MainActor @Suite struct PhoneAdapterTests {
    @Test func whatThePhoneDoesNotHaveIsQuiet() async {
        var reading: CalendarReading?
        NoCalendar().start { reading = $0 }
        #expect(reading == CalendarReading(hasAccount: false, events: []))
        #expect(NoCalls().apps().isEmpty)
        for await _ in NoCalls().changes() { Issue.record("a call on a phone") }
        let keys = NoShortcuts()
        #expect(keys.mac == ShortcutMap.Mac(hasFn: false, sharesKeys: false))
        var heard: Shortcut?? = .none
        keys.listen { heard = .some($0) }
        #expect(heard == .some(nil))
        #expect(await NoSignIn().status(of: .claude) == .missingTool)
    }

    @Test func thePhoneWritesOnlyWithItsOwnModel() {
        #expect(!PhoneWriting().isReady(.claude))
        #expect(!PhoneWriting().isReady(.chatgpt))
    }

    @Test func aRecordingIsHeardAsTheMicrophone() async throws {
        let microphone = RecordedMicrophone(sound: (0..<Sound.rate / 4).map { Float(sin(Double($0) * 0.06)) * 0.4 })
        let heard = Heard()
        microphone.start(onSound: { sound, _ in heard.add(sound) }, onLost: {})
        // Past its end too: then it is silence.
        #expect(await settle { heard.count >= Sound.rate / 2 })
        microphone.stop()
        #expect(heard.loudest > 0.1)
    }

    @Test func aRecordedMicrophoneCanGoAway() async {
        let microphone = RecordedMicrophone(sound: [0.2, 0.2], lostAfter: .milliseconds(200))
        var isLost = false
        microphone.start(onSound: { _, _ in }, onLost: { isLost = true })
        #expect(await settle { isLost })
    }

    #if os(iOS)
    @Test func theMicrophoneHearsOnlyTheRoom() {
        #expect(throws: (any Error).self) { try PhoneSound().source(for: .call, microphone: nil) }
        #expect(PhoneAccess(hearsFile: true).microphone == .granted)
    }
    #endif
}

/// What a recording played, from its own thread.
private final class Heard: @unchecked Sendable {
    /// Guarded by `lock`.
    private let lock = NSLock()
    private var sound: [Float] = []
    func add(_ more: [Float]) { lock.withLock { sound += more } }
    var count: Int { lock.withLock { sound.count } }
    var loudest: Float { lock.withLock { sound.map(abs).max() ?? 0 } }
}
