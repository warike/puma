#if os(macOS)
import AVFoundation
import CoreAudio
import PumaCore

struct SoundError: LocalizedError { let errorDescription: String? }

/// The sound sources of this Mac.
public final class MacSound: SoundSources {
    public init() {}

    public func source(for side: Side, microphone: String?) -> any SoundSource {
        side == .room ? Microphone(microphone) : SystemSound()
    }

    public var microphones: [MicrophoneChoice] { Self.connected }

    public func changes() -> AsyncStream<Microphones> {
        AsyncStream(bufferingPolicy: .bufferingNewest(1)) { continuation in
            let watch = SystemWatch([kAudioHardwarePropertyDevices, kAudioHardwarePropertyDefaultInputDevice]) {
                continuation.yield(Microphones(all: Self.connected, used: AudioObjectID.usedMicrophone))
            }
            continuation.onTermination = { _ in watch.stop() }
        }
    }

    private nonisolated static var connected: [MicrophoneChoice] {
        let inputs = AVCaptureDevice.DiscoverySession(deviceTypes: [.microphone, .external], mediaType: .audio, position: .unspecified).devices
            .map { SoundInput(MicrophoneChoice(id: $0.uniqueID, name: $0.localizedName, link: link(UInt32(bitPattern: $0.transportType))), kind: AudioObjectID.kind(of: $0.uniqueID)) }
        return MicrophoneChoice.pickable(inputs, app: getpid())
    }

    private nonisolated static func link(_ transport: UInt32) -> MicrophoneChoice.Link {
        switch transport {
        case kAudioDeviceTransportTypeBluetooth, kAudioDeviceTransportTypeBluetoothLE: .bluetooth
        case kAudioDeviceTransportTypeUSB, kAudioDeviceTransportTypeThunderbolt, kAudioDeviceTransportTypeFireWire: .cable
        default: .none
        }
    }
}

public final class Microphone: SoundSource {
    private let engine = AVAudioEngine()
    private let chosen: String?
    private var observer: (any NSObjectProtocol)?

    /// `chosen`: the id of a microphone; nil, or one that is not plugged in: the one macOS uses.
    public init(_ chosen: String? = nil) { self.chosen = chosen }

    public func start(onSound: @escaping @Sendable ([Float], Date) -> Void, onLost: @escaping @MainActor () -> Void) throws {
        // Headphones in or out mid-recording: the engine stops itself, so pick up the new input.
        observer = NotificationCenter.default.addObserver(forName: .AVAudioEngineConfigurationChange, object: engine, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { do { try self?.open(onSound) } catch { onLost() } }
        }
        try open(onSound)
    }

    private func open(_ onSound: @escaping @Sendable ([Float], Date) -> Void) throws {
        let input = engine.inputNode
        input.removeTap(onBus: 0)
        if let device = chosen.flatMap(AudioObjectID.device), input.auAudioUnit.deviceID != device { try input.auAudioUnit.setDeviceID(device) }
        let format = input.outputFormat(forBus: 0)
        guard let resample = Resampler(from: format) else { throw SoundError(errorDescription: "No microphone found") }
        input.installTap(onBus: 0, bufferSize: 4_096, format: format, block: Self.reader(resample, onSound))
        engine.prepare()
        try engine.start()
    }

    /// Made off the main actor: the block runs on the audio thread.
    private nonisolated static func reader(_ resample: Resampler, _ onSound: @escaping @Sendable ([Float], Date) -> Void) -> AVAudioNodeTapBlock {
        { buffer, when in
            let sound = resample(buffer)
            if !sound.isEmpty { onSound(sound, Date(heard: when.isHostTimeValid ? when.hostTime : nil, frames: buffer.frameLength, rate: buffer.format.sampleRate)) }
        }
    }

    public func stop() {
        if let observer { NotificationCenter.default.removeObserver(observer) }
        observer = nil
        engine.inputNode.removeTap(onBus: 0)
        engine.stop()
    }
}
#endif
