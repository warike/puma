#if os(iOS)
import AVFoundation
import Foundation
@testable import PumaAdapters
import PumaCore
import PumaMocks
import Testing

/// How the phone's input opens (`PhoneInput`): off the main thread, with a patience, once at a time. Every test hands
/// `PhoneSound` a desk it answers by hand: none opens the real input, whose simulator microphone is the Mac's own.
@MainActor @Suite struct PhoneSoundTests {
    private let desk = HandDesk()
    private let time = HeldTime()
    /// Interruptions of these tests only: other tests tell theirs on the default centre.
    private let center = NotificationCenter()

    private func sound(allowed: Bool = true, builtIn: Bool = true) -> PhoneSound {
        let desk = desk
        return PhoneSound(time: time.time, mayListen: { allowed }, builtIn: { builtIn }, center: center, desk: { changed in
            desk.changed = changed
            return desk
        })
    }

    /// Opens the input and waits until it is on.
    private func opened(_ sound: PhoneSound) async {
        sound.keepOn(until: .at(time.time.now().addingTimeInterval(Link.ready)))
        #expect(await settle { desk.opens == 1 })
        desk.answer()
        #expect(await settle { sound.input == .on })
    }

    @Test func theMainActorIsFreeWhileTheSoundSystemHangs() async throws {
        let sound = sound()
        _ = try sound.source(for: .room, microphone: nil)
        #expect(sound.input == .opening)
        sound.keepOn(until: .at(time.time.now().addingTimeInterval(Link.ready)))
        #expect(sound.input == .opening)
        // The desk has the call and does not answer; the main actor runs on meanwhile.
        #expect(await settle { desk.opens == 1 })
        #expect(sound.input == .opening)
        #expect(!sound.isOn)
        desk.answer()
        #expect(await settle { sound.input == .on })
    }

    /// The keyboard shows the microphone's name only while the input is on; a recording that stands in for it says so.
    @Test func theMicrophonesNameIsSaidOnlyWhileTheInputIsOn() {
        #expect(sound().microphoneName.isEmpty)
        let played = PhoneSound(time: time.time, mayListen: { true }, file: URL(fileURLWithPath: "/tmp/clip.wav"), center: center, desk: { _ in HandDesk() })
        #expect(played.microphoneName == "Recording")
    }

    @Test func theInputOpensAndIsOn() async {
        let sound = sound()
        await opened(sound)
        #expect(sound.isOn)
    }

    @Test func withoutTheMicrophoneAllowedNothingOpens() async {
        let sound = sound(allowed: false)
        sound.keepOn(until: .at(time.time.now().addingTimeInterval(Link.ready)))
        #expect(sound.input == .off)
        #expect(throws: (any Error).self) { try sound.source(for: .room, microphone: nil) }
        #expect(sound.input == .failed(.notAllowed))
        #expect(desk.opens == 0)
    }

    @Test func aRefusedInputLosesTheRecordingOnce() async throws {
        let sound = sound()
        let recording = try sound.source(for: .room, microphone: nil)
        var lost = 0
        try recording.start(onSound: { _, _ in }, onLost: { lost += 1 })
        #expect(await settle { desk.opens == 1 })
        desk.answer(PhoneSoundError(errorDescription: "A call holds the microphone"))
        #expect(await settle { sound.input == .failed(.refused) })
        #expect(lost == 1)
        recording.stop()
        #expect(lost == 1)
    }

    @Test func noAnswerWithinThePatienceIsATrouble() async throws {
        let sound = sound()
        let recording = try sound.source(for: .room, microphone: nil)
        var lost = 0
        try recording.start(onSound: { _, _ in }, onLost: { lost += 1 })
        #expect(await settle { desk.opens == 1 })
        time.pass(PhoneInput.patience - 1)
        await Task.yield()
        #expect(sound.input == .opening)
        time.pass(1)
        #expect(await settle { sound.input == .failed(.noAnswer) })
        #expect(lost == 1)
        desk.answer()
        #expect(await settle { desk.closes == 1 })
    }

    @Test func aSecondOpenDoesNothing() async throws {
        let sound = sound()
        _ = try sound.source(for: .room, microphone: nil)
        sound.keepOn(until: .at(time.time.now().addingTimeInterval(Link.ready)))
        #expect(await settle { desk.opens == 1 })
        desk.answer()
        #expect(await settle { sound.input == .on })
        _ = try sound.source(for: .room, microphone: nil)
        sound.keepOn(until: .at(time.time.now().addingTimeInterval(Link.ready)))
        #expect(sound.input == .on)
        #expect(desk.opens == 1)
    }

    @Test func theEndOfTheHoldClosesTheInput() async throws {
        let sound = sound()
        let recording = try sound.source(for: .room, microphone: nil)
        try recording.start(onSound: { _, _ in }, onLost: {})
        #expect(await settle { desk.opens == 1 })
        desk.answer()
        #expect(await settle { sound.input == .on })
        // The ready time is already over: the note that outlasted it turns the input off when it ends.
        sound.keepOn(until: .at(time.time.now()))
        await sound.holding?.value
        #expect(sound.input == .on)
        recording.stop()
        #expect(sound.input == .off)
        #expect(await settle { desk.closes == 1 })
    }

    @Test func aLateAnswerAfterAFailureIsClosedUnlessANewerOpenRuns() async throws {
        let sound = sound()
        _ = try sound.source(for: .room, microphone: nil)
        #expect(await settle { desk.opens == 1 })
        time.pass(PhoneInput.patience)
        #expect(await settle { sound.input == .failed(.noAnswer) })
        desk.answer()
        #expect(await settle { desk.closes == 1 })
        #expect(sound.input == .failed(.noAnswer))
        // A second try fails too, and a third comes while the second still waits: the desk takes one call at a time.
        _ = try sound.source(for: .room, microphone: nil)
        #expect(await settle { desk.opens == 2 })
        time.pass(PhoneInput.patience)
        #expect(await settle { sound.input == .failed(.noAnswer) })
        _ = try sound.source(for: .room, microphone: nil)
        #expect(sound.input == .opening)
        // The second answers late: its engine is closed first, then the third opens it again, and is on.
        desk.answer()
        #expect(await settle { desk.opens == 3 })
        #expect(desk.closes == 2)
        desk.answer()
        #expect(await settle { sound.input == .on })
        #expect(desk.closes == 2)
    }

    @Test func aFailedInputOpensAgain() async throws {
        let sound = sound()
        _ = try sound.source(for: .room, microphone: nil)
        #expect(await settle { desk.opens == 1 })
        desk.answer(PhoneSoundError(errorDescription: "No microphone found"))
        #expect(await settle { sound.input == .failed(.refused) })
        _ = try sound.source(for: .room, microphone: nil)
        #expect(sound.input == .opening)
        #expect(await settle { desk.opens == 2 })
        desk.answer()
        #expect(await settle { sound.input == .on })
    }

    @Test func anInterruptionTurnsTheInputOff() async {
        let sound = sound()
        await opened(sound)
        center.post(name: AVAudioSession.interruptionNotification, object: AVAudioSession.sharedInstance(),
                          userInfo: [AVAudioSessionInterruptionTypeKey: AVAudioSession.InterruptionType.began.rawValue])
        #expect(sound.input == .off)
        #expect(await settle { desk.closes == 1 })
    }

    @Test func aHeadsetChangeTurnsTheInputOffOrReopensItForARecording() async throws {
        let sound = sound()
        await opened(sound)
        desk.changed?()
        #expect(sound.input == .off)
        // While a recording listens, the input opens again on the new headset.
        let recording = try sound.source(for: .room, microphone: nil)
        try recording.start(onSound: { _, _ in }, onLost: {})
        #expect(await settle { desk.opens == 2 })
        desk.answer()
        #expect(await settle { sound.input == .on })
        desk.changed?()
        #expect(sound.input == .opening)
        #expect(await settle { desk.opens == 3 })
        desk.answer()
        #expect(await settle { sound.input == .on })
        recording.stop()
    }

    @Test func eachMoveIsTold() async {
        let sound = sound()
        var told: [PhoneInput] = []
        sound.onMove = { told.append($0) }
        await opened(sound)
        #expect(told == [.opening, .on])
    }

    /// Only ready, Puma holds the phone's own microphone without the call link, so a headset keeps its full sound.
    @Test func readyOpensTheBuiltInMicrophoneWithoutTheCallLink() async {
        let sound = sound(builtIn: false)
        await opened(sound)
        #expect(desk.sessions.count == 1)
        #expect(desk.sessions.allSatisfy { !$0.options.contains(.headsetMicrophone) && $0.prefersBuiltInMicrophone })
    }

    /// A dictation keeps to the built-in microphone by default: the running session is left as it is.
    @Test func aRecordingOnTheBuiltInMicrophoneChangesNothing() async throws {
        let sound = sound()
        await opened(sound)
        let recording = sound.recording()
        recording.start(onSound: { _, _ in }, onLost: {})
        recording.stop()
        // The desk takes its calls in order: once the close that ends the ready time has reached it, a change would have too.
        sound.keepOn(until: .at(time.time.now()))
        #expect(await settle { desk.closes == 1 })
        #expect(desk.changes.isEmpty)
    }

    /// The person gave recordings the headset's microphone: the session takes the call link while one runs, and lets
    /// it go after.
    @Test func aRecordingOnTheHeadsetTakesTheCallLinkOnlyWhileItRuns() async {
        let sound = sound(builtIn: false)
        await opened(sound)
        let recording = sound.recording()
        recording.start(onSound: { _, _ in }, onLost: {})
        #expect(await settle { desk.changes == [InputSession(for: .recording(builtIn: false))] })
        recording.stop()
        #expect(await settle { desk.changes == [InputSession(for: .recording(builtIn: false)), InputSession(for: .ready)] })
    }

    /// The new route stops the engine by itself: Puma opens it again, with or without a recording, so it stays ready
    /// and the keyboard's next tap still dictates.
    @Test func afterTheSessionChangesPumaStaysReady() async {
        let sound = sound(builtIn: false)
        await opened(sound)
        let recording = sound.recording()
        recording.start(onSound: { _, _ in }, onLost: {})
        #expect(await settle { desk.changes.count == 1 })
        desk.changed?()
        #expect(await settle { desk.opens == 2 })
        desk.answer()
        #expect(await settle { sound.input == .on })
        recording.stop()
        #expect(await settle { desk.changes.count == 2 })
        desk.changed?()
        #expect(await settle { desk.opens == 3 })
        desk.answer()
        #expect(await settle { sound.input == .on })
    }

    /// A change that brought no new route is forgotten once the input goes off: in the next ready time a headset that
    /// comes or goes turns the input off, as it always did, and does not open it again.
    @Test func aChangeWithNoNewRouteIsForgottenWhenTheInputGoes() async {
        let sound = sound(builtIn: false)
        await opened(sound)
        let recording = sound.recording()
        recording.start(onSound: { _, _ in }, onLost: {})
        recording.stop()
        #expect(await settle { desk.changes.count == 2 })
        sound.keepOn(until: .at(time.time.now()))
        #expect(await settle { sound.input == .off })
        sound.keepOn(until: .at(time.time.now().addingTimeInterval(Link.ready)))
        #expect(await settle { desk.opens == 2 })
        desk.answer()
        #expect(await settle { sound.input == .on })
        desk.changed?()
        #expect(sound.input == .off)
        #expect(await settle { desk.closes == 2 })
        #expect(desk.opens == 2)
    }

    /// Ending the ready time opens nothing: an input that is off stays off, and the microphone mark never lights.
    @Test func anEndAlreadyPastOpensNothing() async {
        let sound = sound()
        sound.keepOn(until: .at(time.time.now()))
        await sound.holding?.value
        #expect(desk.opens == 0)
        #expect(sound.input == .off)
    }

    /// The real desk: an engine is made, its input never asked for, and the desk is kept by nobody.
    @Test func theRealDeskRunsOffTheMainThread() async {
        #expect(await EngineDesk(onChange: {}).isOffTheMainThread())
    }
}

/// Time that moves only when the test says: a pause ends once `pass` has moved the clock past it.
@MainActor final class HeldTime {
    private(set) var seconds = 0.0
    private var pauses: [(until: Double, done: CheckedContinuation<Void, Never>)] = []

    /// Held strongly: a task of the sound may ask the time after its test has ended.
    var time: Time {
        Time(now: { [self] in Date(timeIntervalSinceReferenceDate: seconds) }, pause: { [self] length in
            guard length > 0 else { return }
            await withCheckedContinuation { pauses.append((seconds + length, $0)) }
        })
    }

    func pass(_ length: Double) {
        seconds += length
        let over = pauses.filter { $0.until <= seconds }
        pauses.removeAll { $0.until <= seconds }
        over.forEach { $0.done.resume() }
    }
}

/// A desk that answers when the test says, in the order it was asked.
@MainActor final class HandDesk: SoundDesk {
    private(set) var opens = 0
    private(set) var closes = 0
    /// The session of each open, and each change of the running one, in order.
    private(set) var sessions: [InputSession] = []
    private(set) var changes: [InputSession] = []
    private var waiting: [CheckedContinuation<Void, any Error>] = []
    /// What the desk calls when the engine's configuration changes, as a new headset does.
    var changed: (@MainActor @Sendable () -> Void)?

    func open(_ listener: Listener, in session: InputSession) async throws {
        opens += 1
        sessions.append(session)
        try await withCheckedThrowingContinuation { waiting.append($0) }
    }

    func silence() async throws { try await open(Listener(), in: InputSession(for: .file)) }

    func change(to session: InputSession) async { changes.append(session) }

    func close() async { closes += 1 }

    /// Answers the oldest open: nil, it opened; else it failed with that.
    func answer(_ error: (any Error)? = nil) {
        guard !waiting.isEmpty else {
            Issue.record("no open waits")
            return
        }
        let next = waiting.removeFirst()
        if let error { next.resume(throwing: error) } else { next.resume() }
    }
}
#endif
