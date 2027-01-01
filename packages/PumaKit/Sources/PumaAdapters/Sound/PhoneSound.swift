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
    private var cooling: Task<Void, Never>?

    /// `file`: a recording that is heard instead of the room, for the simulator; `lostAfter`: when that microphone goes away.
    public init(file: URL? = nil, lostAfter: Duration? = nil) {
        self.file = file
        self.lostAfter = lostAfter
    }

    public let microphones: [MicrophoneChoice] = []

    public func changes() -> AsyncStream<Microphones> { AsyncStream(bufferingPolicy: .bufferingNewest(1)) { $0.finish() } }

    public func source(for side: Side, microphone: String?) throws -> any SoundSource {
        guard side == .room else { throw PhoneSoundError(errorDescription: "An app cannot hear the other side of a phone call") }
        if let file { return try RecordedMicrophone(file, lostAfter: lostAfter) }
        try open()
        return PhoneMicrophone(listener: listener)
    }

    /// Keeps the input on, the sound dropped, until `end`; then it stops and the microphone mark goes away.
    public func keepOn(until end: Date) {
        try? (file == nil ? open() : playSilence())
        cooling?.cancel()
        cooling = Task { [weak self] in
            try? await Task.sleep(for: .seconds(max(0, end.timeIntervalSinceNow)))
            guard !Task.isCancelled, let self, !self.listener.isOn else { return }
            self.engine.inputNode.removeTap(onBus: 0)
            self.engine.stop()
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        }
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

    private func open() throws {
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

    var isOn: Bool { lock.withLock { onSound != nil } }
    func listen(_ onSound: (@Sendable ([Float], Date) -> Void)?) { lock.withLock { self.onSound = onSound } }
    func hear(_ sound: [Float], _ at: Date) { lock.withLock { onSound }?(sound, at) }
}

/// One recording's share of the input that `PhoneSound` keeps on.
final class PhoneMicrophone: SoundSource {
    private let listener: Listener

    init(listener: Listener) { self.listener = listener }

    func start(onSound: @escaping @Sendable ([Float], Date) -> Void, onLost: @escaping @MainActor () -> Void) { listener.listen(onSound) }
    func stop() { listener.listen(nil) }
}
#endif
