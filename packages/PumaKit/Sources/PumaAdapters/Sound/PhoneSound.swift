#if os(iOS)
import AVFoundation
import PumaCore

/// The iPhone's and the iPad's microphone. iOS lets no app start listening from the background, so after a dictation,
/// and while Puma is open, the input stays on until `keepOn(until:)` ends: the Puma keyboard can then start the next
/// dictation from any app. Between dictations the sound is dropped, never kept.
///
/// The engine lives in a `SoundDesk`, off the main thread: a sound system that does not answer, or a microphone a call
/// holds, keeps only the desk waiting. `input` says where the input stands, and only `move(to:)` changes it.
public final class PhoneSound: SoundSources {
    public private(set) var input = PhoneInput.off
    private let listener = Listener()
    private let time: Time
    private let mayListen: @MainActor () -> Bool
    private let makeDesk: @MainActor (@escaping @MainActor @Sendable () -> Void) -> any SoundDesk
    private lazy var desk = makeDesk { [weak self] in self?.engineChanged() }
    /// Turns the input off at the end of the ready time, or when the recording that outlasted it ends.
    private lazy var hold = MicrophoneHold(time: time) { [weak self] in self?.turnOff() }
    /// Each open counts, so that a late answer knows whether a newer open runs.
    private var attempt = 0
    private var opening: Task<Void, Never>?
    private var patience: Task<Void, Never>?
    private var closing: Task<Void, Never>?
    private let center: NotificationCenter
    private var observer: (any NSObjectProtocol)?
    #if DEBUG
    private let file: URL?
    private let lostAfter: Duration?
    #endif

    #if DEBUG
    /// `file`: a recording that is heard instead of the room, for the simulator; `lostAfter`: when that microphone goes
    /// away. Only in a build for development: a release build has no stand-in.
    public convenience init(file: URL? = nil, lostAfter: Duration? = nil) {
        self.init(time: .system, mayListen: { file != nil || Self.microphoneIsAllowed() }, file: file, lostAfter: lostAfter)
    }
    #else
    public convenience init() {
        self.init(time: .system, mayListen: Self.microphoneIsAllowed)
    }
    #endif

    /// `mayListen`: the person allowed the microphone; `center`: where the interruptions are told; `desk`: makes the
    /// place the engine lives, handed what to call when the engine's configuration changes.
    init(time: Time, mayListen: @escaping @MainActor () -> Bool, file: URL? = nil, lostAfter: Duration? = nil, center: NotificationCenter = .default,
         desk: @escaping @MainActor (@escaping @MainActor @Sendable () -> Void) -> any SoundDesk = { EngineDesk(onChange: $0) }) {
        self.time = time
        self.mayListen = mayListen
        self.center = center
        makeDesk = desk
        #if DEBUG
        self.file = file
        self.lostAfter = lostAfter
        #endif
        // A call, Siri or an alarm takes the microphone: the recording is lost, as on the Mac, so what was heard goes in.
        observer = center.addObserver(forName: AVAudioSession.interruptionNotification, object: AVAudioSession.sharedInstance(), queue: .main) { [weak self] note in
            let type = (note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt).flatMap(AVAudioSession.InterruptionType.init)
            guard type == .began else { return }
            MainActor.assumeIsolated { self?.interrupted() }
        }
    }

    isolated deinit { observer.map(center.removeObserver) }

    public let microphones: [MicrophoneChoice] = []

    public func changes() -> AsyncStream<Microphones> { AsyncStream(bufferingPolicy: .bufferingNewest(1)) { $0.finish() } }

    /// The recording's share of the input at once; the input opens meanwhile, and a recording it fails is lost.
    public func source(for side: Side, microphone: String?) throws -> any SoundSource {
        guard side == .room else { throw PhoneSoundError(errorDescription: "An app cannot hear the other side of a phone call") }
        #if DEBUG
        if let file { return try RecordedMicrophone(file, lostAfter: lostAfter) }
        #endif
        guard mayListen() else {
            if !input.isOpening { move(to: .failed(.notAllowed)) }
            throw PhoneSoundError(errorDescription: "The microphone is not allowed")
        }
        open()
        return recording()
    }

    /// One recording's share of the input.
    func recording() -> PhoneMicrophone {
        PhoneMicrophone(listener: listener) { [weak self] in self?.recordingChanged($0) }
    }

    /// Keeps the input on, the sound dropped, until `end`; then it stops and the microphone mark goes away. Before the
    /// person has allowed the microphone, nothing opens: iOS would ask at once, before they pressed anything.
    public func keepOn(until end: Date) {
        guard mayListen() else { return }
        open()
        hold.keep(until: end)
    }

    /// The input is on, or the silence that keeps the app awake while a file stands in for it.
    public var isOn: Bool { input == .on }

    /// Waits for the end of the ready time; tests await it.
    var holding: Task<Void, Never>? { hold.waiting }

    /// The one place that moves `input`.
    private func move(to next: PhoneInput) { input = next }

    /// Off or failed → opening; opening or on stays.
    private func open() {
        guard !input.isOpening else { return }
        attempt += 1
        move(to: .opening)
        let id = attempt, desk = desk, listener = listener
        #if DEBUG
        let hearsFile = file != nil
        #else
        let hearsFile = false
        #endif
        opening = Task { [weak self] in
            do {
                if hearsFile { try await desk.silence() } else { try await desk.open(listener) }
                guard let self else { return await desk.close() }
                self.opened(id)
            } catch {
                self?.failed(id, .refused)
            }
        }
        patience?.cancel()
        patience = Task { [weak self, time] in
            await time.pause(PhoneInput.patience)
            guard !Task.isCancelled else { return }
            self?.failed(id, .noAnswer)
        }
    }

    /// The desk opened. A late answer, to an open that failed or was turned off, closes the engine again, unless a
    /// newer open runs: that one uses the same engine.
    private func opened(_ id: Int) {
        guard id == attempt, input == .opening else {
            if !input.isOpening { close() }
            return
        }
        patience?.cancel()
        move(to: .on)
    }

    /// Opening → failed; whoever listens loses the recording.
    private func failed(_ id: Int, _ trouble: PhoneInput.Trouble) {
        guard id == attempt, input == .opening else { return }
        patience?.cancel()
        move(to: .failed(trouble))
        listener.lose()
    }

    /// A recording starts or ends. One that starts on an input that failed is lost at once.
    private func recordingChanged(_ isOn: Bool) {
        hold.recording(isOn)
        guard isOn else { return }
        if case .failed = input { listener.lose() }
    }

    /// The hold is over: the input goes off, and the engine stops.
    private func turnOff() {
        guard input != .off else { return }
        move(to: .off)
        patience?.cancel()
        close()
    }

    private func interrupted() {
        listener.lose()
        turnOff()
    }

    /// Headphones in or out: the engine stops itself. Off, and open again while a recording listens.
    private func engineChanged() {
        guard input == .on else { return }
        move(to: .off)
        close()
        if listener.isOn { open() }
    }

    /// Tasks start in the order they are made, and the desk takes its calls in that order: a close and an open
    /// right after it reach the engine in turn.
    private func close() {
        let desk = desk
        closing = Task { await desk.close() }
    }

    /// The person allowed the microphone, on a phone: the simulator's is the Mac's own.
    static func microphoneIsAllowed() -> Bool { mayAskTheMicrophone && AVAudioApplication.shared.recordPermission == .granted }

    /// A simulator build never opens the microphone, whatever the launch arguments.
    #if targetEnvironment(simulator)
    static let mayAskTheMicrophone = false
    #else
    static let mayAskTheMicrophone = true
    #endif
}

struct PhoneSoundError: LocalizedError { let errorDescription: String? }

/// Who hears the input now: one dictation or one notetaker at a time, or nobody. The audio thread reads it and the main
/// actor changes it, both under `lock`.
final class Listener: @unchecked Sendable {
    private let lock = NSLock()
    private var onSound: (@Sendable ([Float], Date) -> Void)?
    private var onLost: (@MainActor () -> Void)?

    var isOn: Bool { lock.withLock { onSound != nil } }
    func listen(_ onSound: (@Sendable ([Float], Date) -> Void)?, onLost: (@MainActor () -> Void)? = nil) {
        lock.withLock { (self.onSound, self.onLost) = (onSound, onLost) }
    }
    func hear(_ sound: [Float], _ at: Date) { lock.withLock { onSound }?(sound, at) }
    /// The microphone went away: whoever hears it now is told once.
    @MainActor func lose() { lock.withLock { defer { onLost = nil }; return onLost }?() }
}

/// One recording's share of the input that `PhoneSound` keeps on.
final class PhoneMicrophone: SoundSource {
    private let listener: Listener
    private let isRecording: @MainActor (Bool) -> Void

    /// `isRecording`: told when this recording starts and ends.
    init(listener: Listener, isRecording: @escaping @MainActor (Bool) -> Void) {
        self.listener = listener
        self.isRecording = isRecording
    }

    func start(onSound: @escaping @Sendable ([Float], Date) -> Void, onLost: @escaping @MainActor () -> Void) {
        listener.listen(onSound, onLost: onLost)
        isRecording(true)
    }

    func stop() {
        listener.listen(nil)
        isRecording(false)
    }
}
#endif
