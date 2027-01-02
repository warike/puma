#if os(iOS)
import AVFoundation
import PumaCore

/// The iPhone's and the iPad's microphone. iOS lets no app start listening from the background, so after a dictation,
/// and while Puma is open, the input stays on until `keepOn(until:)` ends: the Puma keyboard can then start the next
/// dictation from any app. Between dictations the sound is dropped, never kept.
///
/// The engine lives in a `SoundDesk`, off the main thread: a sound system that does not answer, or a microphone a call
/// holds, keeps only the desk waiting. `input` says where the input stands; `InputMachine` moves it, and `send(_:)` is
/// the one way in.
public final class PhoneSound: SoundSources {
    private var machine = InputMachine()
    private let listener = Listener()
    private let time: Time
    private let mayListen: @MainActor () -> Bool
    /// A recording keeps to the phone's own microphone, even with a headset in: the person's choice in Settings.
    private let keepsBuiltIn: @MainActor () -> Bool
    private let makeDesk: @MainActor (@escaping @MainActor @Sendable () -> Void) -> any SoundDesk
    private lazy var desk = makeDesk { [weak self] in self?.engineChanged() }
    /// Turns the input off at the end of the ready time, or when the recording that outlasted it ends.
    private lazy var hold = MicrophoneHold(time: time) { [weak self] in self?.turnOff() }
    /// The desk's calls, one after another: each waits for the last, so a close reaches the engine before the next open.
    private var deskWork: Task<Void, Never>?
    /// Waits `PhoneInput.patience` for the open under way.
    private var patience: Task<Void, Never>?
    /// Told each time the input moves: the keyboard hears at once that Puma is ready.
    public var onMove: @MainActor (PhoneInput) -> Void = { _ in }
    private let center: NotificationCenter
    private var observer: (any NSObjectProtocol)?
    /// A change of the session was asked for: the engine stops itself at the new route, and opens again, whether a
    /// recording listens or not, so Puma stays ready.
    private var awaitsNewRoute = false
    #if DEBUG
    private let file: URL?
    private let lostAfter: Duration?
    #endif

    #if DEBUG
    /// `file`: a recording that is heard instead of the room, for the simulator; `lostAfter`: when that microphone goes
    /// away. Only in a build for development: a release build has no stand-in.
    /// `builtIn`: a recording keeps to the phone's own microphone.
    public convenience init(file: URL? = nil, lostAfter: Duration? = nil, builtIn: @escaping @MainActor () -> Bool = { true }) {
        self.init(time: .system, mayListen: { file != nil || Self.microphoneIsAllowed() }, builtIn: builtIn, file: file, lostAfter: lostAfter)
    }
    #else
    /// `builtIn`: a recording keeps to the phone's own microphone.
    public convenience init(builtIn: @escaping @MainActor () -> Bool = { true }) {
        self.init(time: .system, mayListen: Self.microphoneIsAllowed, builtIn: builtIn)
    }
    #endif

    /// `mayListen`: the person allowed the microphone; `center`: where the interruptions are told; `desk`: makes the
    /// place the engine lives, handed what to call when the engine's configuration changes.
    init(time: Time, mayListen: @escaping @MainActor () -> Bool, builtIn: @escaping @MainActor () -> Bool = { true }, file: URL? = nil, lostAfter: Duration? = nil, center: NotificationCenter = .default,
         desk: @escaping @MainActor (@escaping @MainActor @Sendable () -> Void) -> any SoundDesk = { EngineDesk(onChange: $0) }) {
        self.time = time
        self.mayListen = mayListen
        keepsBuiltIn = builtIn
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
            send(.notAllowed)
            throw PhoneSoundError(errorDescription: "The microphone is not allowed")
        }
        send(.open)
        return recording()
    }

    /// One recording's share of the input.
    func recording() -> PhoneMicrophone {
        PhoneMicrophone(listener: listener) { [weak self] in self?.recordingChanged($0) }
    }

    /// Keeps the input on, the sound dropped, until `end`; then it stops and the microphone mark goes away. Before the
    /// person has allowed the microphone, nothing opens: iOS would ask at once, before they pressed anything.
    /// An end already past opens nothing: it only turns the input off, once no recording runs.
    public func keepOn(until end: Date) {
        guard mayListen() else { return }
        if end > time.now() { send(.open) }
        hold.keep(until: end)
    }

    /// Where the input stands.
    public var input: PhoneInput { machine.input }

    /// The input is on, or the silence that keeps the app awake while a file stands in for it.
    public var isOn: Bool { input == .on }

    /// The name of the microphone the input hears with, as iOS says it, for the keyboard to show; empty while it is off.
    /// A recording that stands in for it says so.
    public var microphoneName: String {
        #if DEBUG
        if file != nil { return "Recording" }
        #endif
        guard input == .on else { return "" }
        return AVAudioSession.sharedInstance().currentRoute.inputs.first?.portName ?? ""
    }

    /// Waits for the end of the ready time; tests await it.
    var holding: Task<Void, Never>? { hold.waiting }

    /// What happened, to the machine; then what it says to do.
    private func send(_ event: InputMachine.Event) {
        let before = machine.input
        for effect in machine.take(event) {
            switch effect {
            case .open(let attempt): open(attempt)
            case .close: onDesk { await $0.close() }
            case .lose: listener.lose()
            }
        }
        if machine.input != .opening { patience?.cancel() }
        // A change asked for only counts while the input it was asked on is open: off, failed or lost, it is forgotten.
        if ![.on, .opening].contains(machine.input) { awaitsNewRoute = false }
        if machine.input != before { onMove(machine.input) }
    }

    /// What the input is held for now: only ready, or a recording on the microphone the person chose.
    var session: InputSession { InputSession(for: listener.isOn ? .recording(builtIn: keepsBuiltIn()) : .ready) }

    private func open(_ attempt: Int) {
        let listener = listener, session = session, hearsFile = hearsFile
        onDesk { [weak self] desk in
            do {
                if hearsFile { try await desk.silence() } else { try await desk.open(listener, in: session) }
                guard let self else { return await desk.close() }
                send(.opened(attempt: attempt))
            } catch {
                self?.send(.failed(attempt: attempt, .refused))
            }
        }
        patience?.cancel()
        patience = Task { [weak self, time] in
            await time.pause(PhoneInput.patience)
            guard !Task.isCancelled else { return }
            self?.send(.failed(attempt: attempt, .noAnswer))
        }
    }

    /// After the desk's last call: the desk takes them in the order they were made.
    private func onDesk(_ work: @escaping @MainActor (any SoundDesk) async -> Void) {
        let desk = desk, previous = deskWork
        deskWork = Task {
            await previous?.value
            await work(desk)
        }
    }

    /// A recording starts or ends on an input that is on: the session follows, when it asks for other options.
    private func recordingChanged(_ isOn: Bool) {
        let before = InputSession(for: isOn ? .ready : .recording(builtIn: keepsBuiltIn())), now = session
        hold.recording(isOn)
        if isOn { send(.recordingStarts) }
        // After an open still under way too: the desk takes its calls in order.
        if [.on, .opening].contains(machine.input), now != before, !hearsFile {
            awaitsNewRoute = true
            onDesk { await $0.change(to: now) }
        }
    }

    private var hearsFile: Bool {
        #if DEBUG
        file != nil
        #else
        false
        #endif
    }

    private func turnOff() { send(.end) }

    private func interrupted() { send(.interrupted) }

    /// Headphones in or out, or a session change Puma asked for: the engine stops itself. Off, and open again while a
    /// recording listens or after the change Puma asked for.
    private func engineChanged() {
        send(.changed(isListening: listener.isOn || awaitsNewRoute))
        awaitsNewRoute = false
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
