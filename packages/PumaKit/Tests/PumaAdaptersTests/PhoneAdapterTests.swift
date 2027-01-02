#if os(iOS)
import AVFoundation
#endif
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

    /// However short or empty the recording, no piece of it reaches past its end: after it, silence.
    @Test func aShortOrEmptyRecordingNeverReachesPastItsEnd() async {
        #expect(RecordedMicrophone.piece(of: [], at: 0, count: 3) == [0, 0, 0])
        #expect(RecordedMicrophone.piece(of: [0.5], at: 0, count: 3) == [0.5, 0, 0])
        #expect(RecordedMicrophone.piece(of: [0.5, 0.25], at: 1, count: 3) == [0.25, 0, 0])
        #expect(RecordedMicrophone.piece(of: [0.5, 0.25], at: 7, count: 2) == [0, 0])
        #expect(RecordedMicrophone.piece(of: [0.5, 0.25], at: -1, count: 2) == [0.5, 0.25])
        #expect(RecordedMicrophone.piece(of: [0.5], at: 0, count: -1) == [])
        let microphone = RecordedMicrophone(sound: []), heard = Heard()
        microphone.start(onSound: { sound, _ in heard.add(sound) }, onLost: {})
        #expect(await settle { heard.count >= RecordedMicrophone.tenth })
        microphone.stop()
        #expect(heard.loudest == 0)
    }

    @Test func theMicrophoneGoesAtTheEndOfTheReadyTime() async {
        let clock = DrivenTime()
        var stops = 0
        let hold = MicrophoneHold(time: clock.time) { stops += 1 }
        hold.keep(until: .at(clock.time.now().addingTimeInterval(Link.ready)))
        await hold.waiting?.value
        #expect(stops == 1)
        #expect(clock.seconds == Link.ready)
    }

    @Test func aNoteThatOutlastsTheReadyTimeTurnsItOffWhenItEnds() async {
        let clock = DrivenTime()
        var stops = 0
        let hold = MicrophoneHold(time: clock.time) { stops += 1 }
        hold.recording(true)
        hold.keep(until: .at(clock.time.now().addingTimeInterval(Link.ready)))
        await hold.waiting?.value
        #expect(stops == 0)
        hold.recording(false)
        #expect(stops == 1)
    }

    @Test func aNewReadyTimeMovesTheEnd() async {
        let clock = DrivenTime()
        var stops = 0
        let hold = MicrophoneHold(time: clock.time) { stops += 1 }
        hold.keep(until: .at(clock.time.now().addingTimeInterval(Link.ready)))
        hold.keep(until: .at(clock.time.now().addingTimeInterval(2 * Link.ready)))
        await hold.waiting?.value
        #expect(stops == 1)
        #expect(clock.seconds == 2 * Link.ready)
    }

    /// Never: the microphone stays on until the person ends it, with no wait that long.
    @Test func aReadyTimeWithNoEndWaitsForNothing() async {
        let clock = DrivenTime()
        var stops = 0
        let hold = MicrophoneHold(time: clock.time) { stops += 1 }
        hold.keep(until: .noEnd)
        #expect(hold.waiting == nil)
        hold.recording(true)
        hold.recording(false)
        #expect(stops == 0)
        hold.keep(until: .at(clock.time.now()))
        await hold.waiting?.value
        #expect(stops == 1)
    }

    #if os(iOS)
    /// While Puma is only ready, no call link to a headset: AirPods keep their full sound. Only a recording the person
    /// gave the headset's microphone asks for it. What the sound is on a real phone is proven there, not here.
    @Test func theSessionAsksTheSystemForTheCallLinkOnlyForAHeadsetsRecording() {
        #expect(InputSession(for: .ready).systemOptions == [.mixWithOthers, .defaultToSpeaker, .allowBluetoothA2DP])
        #expect(InputSession(for: .recording(builtIn: true)).systemOptions == [.mixWithOthers, .defaultToSpeaker, .allowBluetoothA2DP])
        #expect(InputSession(for: .recording(builtIn: false)).systemOptions == [.mixWithOthers, .defaultToSpeaker, .allowBluetoothHFP])
        #expect(InputSession(for: .file).systemOptions == [.mixWithOthers])
    }
    #endif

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

    #if targetEnvironment(simulator)
    /// The simulator's microphone is the Mac's own: nothing here asks for it or opens it, whatever the launch arguments.
    /// The test reads the gates and calls nothing behind them: were one open, the call would reach the Mac's microphone.
    /// Behind the gates: `PhoneSound()` listens only where `microphoneIsAllowed()` says so (a shut `mayListen` throws
    /// and opens nothing, `PhoneSoundTests.withoutTheMicrophoneAllowedNothingOpens`), and `askForMicrophone()` is
    /// `false` in a simulator build, which the `sim-no-mic` lint keeps.
    @Test func theSimulatorNeverReachesTheMicrophone() {
        #expect(!PhoneSound.mayAskTheMicrophone)
        #expect(!PhoneSound.microphoneIsAllowed())
        #expect(PhoneAccess().microphone == .denied)
    }
    #endif

    /// A call, Siri or an alarm takes the microphone: the recording is lost, so what was heard still goes in. The test
    /// never opens the input: the simulator's microphone is the Mac's own.
    @Test func anInterruptionLosesTheRecording() {
        let sound = PhoneSound(), recording = sound.recording()
        var lost = 0
        recording.start(onSound: { _, _ in }, onLost: { lost += 1 })
        interrupt(.ended)
        #expect(lost == 0)
        interrupt(.began)
        #expect(lost == 1)
        recording.stop()
        interrupt(.began)
        #expect(lost == 1)
    }

    private func interrupt(_ type: AVAudioSession.InterruptionType) {
        NotificationCenter.default.post(name: AVAudioSession.interruptionNotification, object: AVAudioSession.sharedInstance(),
                                        userInfo: [AVAudioSessionInterruptionTypeKey: type.rawValue])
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
