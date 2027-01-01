#if os(iOS)
import AVFoundation
import PumaCore

/// The iPhone's and the iPad's microphone. iOS lets no app start listening from the background, so after a dictation,
/// and while Puma is open, the input stays on until `keepOn(until:)` ends: the Puma keyboard can then start the next
/// dictation from any app. Between dictations the sound is dropped, never kept.
public final class PhoneSound: SoundSources {
    private let engine = AVAudioEngine()
    private let listener = Listener()
    private let file: URL?
    private let lostAfter: Duration?
    /// Turns the input off at the end of the ready time, or when the recording that outlasted it ends.
    private lazy var hold = MicrophoneHold { [weak self] in self?.turnOff() }
    private var observers: [any NSObjectProtocol] = []

    /// `file`: a recording that is heard instead of the room, for the simulator; `lostAfter`: when that microphone goes away.
    public init(file: URL? = nil, lostAfter: Duration? = nil) {
        self.file = file
        self.lostAfter = lostAfter
        let center = NotificationCenter.default
        // A call, Siri or an alarm takes the microphone: the recording is lost, as on the Mac, so what was heard goes in.
        observers.append(center.addObserver(forName: AVAudioSession.interruptionNotification, object: AVAudioSession.sharedInstance(), queue: .main) {
            [listener] note in
            let type = (note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt).flatMap(AVAudioSession.InterruptionType.init)
            if type == .began { MainActor.assumeIsolated { listener.lose() } }
        })
        // Headphones in or out mid-recording: the engine stops itself, so pick up the new input, or lose the recording.
        observers.append(center.addObserver(forName: .AVAudioEngineConfigurationChange, object: engine, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, self.listener.isOn else { return }
                do { try self.open() } catch { self.listener.lose() }
            }
        })
    }

    isolated deinit { observers.forEach(NotificationCenter.default.removeObserver) }

    public let microphones: [MicrophoneChoice] = []

    public func changes() -> AsyncStream<Microphones> { AsyncStream(bufferingPolicy: .bufferingNewest(1)) { $0.finish() } }

    public func source(for side: Side, microphone: String?) throws -> any SoundSource {
        guard side == .room else { throw PhoneSoundError(errorDescription: "An app cannot hear the other side of a phone call") }
        if let file { return try RecordedMicrophone(file, lostAfter: lostAfter) }
        try open()
        return recording()
    }

    /// One recording's share of the input, which is already on.
    func recording() -> PhoneMicrophone {
        PhoneMicrophone(listener: listener) { [weak self] in self?.hold.recording($0) }
    }

    /// Keeps the input on, the sound dropped, until `end`; then it stops and the microphone mark goes away. Before the
    /// person has allowed the microphone, nothing opens: iOS would ask at once, before they pressed anything.
    public func keepOn(until end: Date) {
        guard file != nil || Self.mayAskTheMicrophone && AVAudioApplication.shared.recordPermission == .granted else { return }
        try? (file == nil ? open() : playSilence())
        hold.keep(until: end)
    }

    /// Asking for `inputNode` makes the input, so only a running engine that listens to the room is asked for it.
    /// The input is on, or the silence that keeps the app awake while a file stands in for it. After a call or a headset
    /// change the engine may have stopped by itself.
    public var isOn: Bool { engine.isRunning }

    private func turnOff() {
        guard engine.isRunning else { return }
        if file == nil { engine.inputNode.removeTap(onBus: 0) }
        engine.stop()
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    /// With a file for a microphone, the app still has to stay awake in the background: it plays silence, at no volume.
    private func playSilence() throws {
        guard !engine.isRunning else { return }
        try AVAudioSession.sharedInstance().setCategory(.playback, options: [.mixWithOthers])
        try AVAudioSession.sharedInstance().setActive(true)
        let player = AVAudioPlayerNode(), format = AVAudioFormat(standardFormatWithSampleRate: Double(Sound.rate), channels: 1)
        guard let format, let silence = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(Sound.rate)) else { return }
        silence.frameLength = silence.frameCapacity
        engine.attach(player)
        engine.connect(player, to: engine.mainMixerNode, format: format)
        engine.mainMixerNode.outputVolume = 0
        try engine.start()
        player.scheduleBuffer(silence, at: nil, options: .loops)
        player.play()
    }

    /// The simulator's microphone is the Mac's own: a simulator build never opens it, whatever the launch arguments.
    #if targetEnvironment(simulator)
    static let mayAskTheMicrophone = false
    #else
    static let mayAskTheMicrophone = true
    #endif

    private func open() throws {
        guard Self.mayAskTheMicrophone else { throw PhoneSoundError(errorDescription: "The simulator never opens the microphone: it is the Mac's own") }
        guard !engine.isRunning else { return }
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playAndRecord, mode: .measurement, options: [.mixWithOthers, .defaultToSpeaker, .allowBluetoothHFP])
        try session.setActive(true)
        let input = engine.inputNode, format = input.outputFormat(forBus: 0)
        guard let resample = Resampler(from: format) else { throw PhoneSoundError(errorDescription: "No microphone found") }
        input.removeTap(onBus: 0)
        input.installTap(onBus: 0, bufferSize: 4_096, format: format, block: Self.reader(resample, listener))
        engine.prepare()
        try engine.start()
    }

    /// Made off the main actor: the block runs on the audio thread.
    private nonisolated static func reader(_ resample: Resampler, _ listener: Listener) -> AVAudioNodeTapBlock {
        { buffer, when in
            guard listener.isOn else { return }
            let sound = resample(buffer)
            if !sound.isEmpty { listener.hear(sound, Date(heard: when.isHostTimeValid ? when.hostTime : nil, frames: buffer.frameLength, rate: buffer.format.sampleRate)) }
        }
    }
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
