#if os(iOS)
import AVFoundation
import PumaCore

/// Where the engine lives, so that nothing on the main actor waits for the sound system.
protocol SoundDesk: Sendable {
    /// Starts the input and hands what it hears to `listener`; already on, it does nothing.
    func open(_ listener: Listener) async throws
    /// Plays silence at no volume, which keeps the app awake while a file stands in for the microphone.
    func silence() async throws
    /// Stops the engine, if it runs.
    func close() async
}

/// The real desk: the engine on a queue of its own. A sound system that does not answer for seconds holds only this
/// queue, never the main thread nor the pool the other tasks run on.
actor EngineDesk: SoundDesk {
    private let queue = DispatchSerialQueue(label: "puma.phone-sound")
    nonisolated var unownedExecutor: UnownedSerialExecutor { queue.asUnownedSerialExecutor() }
    private let engine = AVAudioEngine()
    private let observer: any NSObjectProtocol
    /// The input is tapped: only then is `inputNode` asked for again, to remove the tap.
    private var isListening = false
    /// The audio session was turned on, also by an open that failed after it: a close turns it off.
    private var sessionIsOn = false

    /// `onChange`: the engine's configuration changed, as a new headset does, and it stopped itself.
    init(onChange: @escaping @MainActor @Sendable () -> Void) {
        observer = NotificationCenter.default.addObserver(forName: .AVAudioEngineConfigurationChange, object: engine, queue: .main) { _ in
            MainActor.assumeIsolated { onChange() }
        }
    }

    isolated deinit { NotificationCenter.default.removeObserver(observer) }

    func open(_ listener: Listener) throws {
        #if targetEnvironment(simulator)
        throw PhoneSoundError(errorDescription: "The simulator never opens the microphone: it is the Mac's own")
        #else
        guard !engine.isRunning else { return }
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playAndRecord, mode: .measurement, options: [.mixWithOthers, .defaultToSpeaker, .allowBluetoothHFP])
        try session.setActive(true)
        sessionIsOn = true
        let input = engine.inputNode, format = input.outputFormat(forBus: 0)
        guard let resample = Resampler(from: format) else { throw PhoneSoundError(errorDescription: "No microphone found") }
        input.removeTap(onBus: 0)
        input.installTap(onBus: 0, bufferSize: 4_096, format: format, block: Self.reader(resample, listener))
        isListening = true
        engine.prepare()
        try engine.start()
        #endif
    }

    func silence() throws {
        guard !engine.isRunning else { return }
        try AVAudioSession.sharedInstance().setCategory(.playback, options: [.mixWithOthers])
        try AVAudioSession.sharedInstance().setActive(true)
        sessionIsOn = true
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

    func close() {
        if isListening { engine.inputNode.removeTap(onBus: 0) }
        isListening = false
        if engine.isRunning { engine.stop() }
        guard sessionIsOn else { return }
        sessionIsOn = false
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    /// For the test that proves the desk is off the main thread.
    func isOffTheMainThread() -> Bool { pthread_main_np() == 0 }

    /// Made off the actor: the block runs on the audio thread.
    private nonisolated static func reader(_ resample: Resampler, _ listener: Listener) -> AVAudioNodeTapBlock {
        { buffer, when in
            guard listener.isOn else { return }
            let sound = resample(buffer)
            if !sound.isEmpty { listener.hear(sound, Date(heard: when.isHostTimeValid ? when.hostTime : nil, frames: buffer.frameLength, rate: buffer.format.sampleRate)) }
        }
    }
}

#endif
