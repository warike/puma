#if os(macOS)
import AVFoundation
import CoreAudio
import PumaCore

/// What the Mac is playing: the other people in a call, whichever app the call is in. Playback itself is untouched.
/// macOS asks the person once, and hands over plain silence until they allow it.
public final class SystemSound: SoundSource {
    private static let name = "Puma"

    private var tap = AudioObjectID.none
    private var device = AudioObjectID.none
    private var reader: AudioDeviceIOProcID?
    private let queue = DispatchQueue(label: "system-sound", qos: .userInteractive)

    public init() {}

    private static func check(_ status: OSStatus, _ what: String) throws {
        guard status != noErr else { return }
        throw SoundError(errorDescription: "Cannot hear the Mac's sound (\(what) \(status))")
    }

    /// The Mac's sound never ends by itself, so there is no `onLost` to call.
    public func start(onSound: @escaping @Sendable ([Float], Date) -> Void, onLost: @escaping @MainActor () -> Void) throws {
        do { try open(onSound) } catch {
            stop()
            throw error
        }
    }

    private func open(_ onSound: @escaping @Sendable ([Float], Date) -> Void) throws {
        let description = CATapDescription(monoGlobalTapButExcludeProcesses: [])
        description.name = Self.name
        description.isPrivate = true
        description.muteBehavior = .unmuted
        try Self.check(AudioHardwareCreateProcessTap(description, &tap), "tap")

        guard var format = tap.values(kAudioTapPropertyFormat, AudioStreamBasicDescription()).first,
              let input = AVAudioFormat(streamDescription: &format), let resample = Resampler(from: input) else {
            throw SoundError(errorDescription: "Cannot hear the Mac's sound (unknown format)")
        }
        let settings: [String: Any] = [
            kAudioAggregateDeviceNameKey: Self.name,
            kAudioAggregateDeviceUIDKey: UUID().uuidString,
            kAudioAggregateDeviceIsPrivateKey: true,
            kAudioAggregateDeviceTapAutoStartKey: true,
            kAudioAggregateDeviceTapListKey: [[kAudioSubTapUIDKey: description.uuid.uuidString, kAudioSubTapDriftCompensationKey: true]],
        ]
        try Self.check(AudioHardwareCreateAggregateDevice(settings as CFDictionary, &device), "device")
        try Self.check(AudioDeviceCreateIOProcIDWithBlock(&reader, device, queue, Self.reader(input, resample, onSound)), "reader")
        try Self.check(AudioDeviceStart(device, reader), "start")
    }

    /// Made off the main actor: the block runs on the source's own queue.
    private nonisolated static func reader(_ format: AVAudioFormat, _ resample: Resampler, _ onSound: @escaping @Sendable ([Float], Date) -> Void) -> AudioDeviceIOBlock {
        { _, data, time, _, _ in
            guard let buffer = AVAudioPCMBuffer(pcmFormat: format, bufferListNoCopy: data, deallocator: nil) else { return }
            let sound = resample(buffer), host = time.pointee.mFlags.contains(.hostTimeValid) ? time.pointee.mHostTime : nil
            if !sound.isEmpty { onSound(sound, Date(heard: host, frames: buffer.frameLength, rate: format.sampleRate)) }
        }
    }

    public func stop() {
        if let reader {
            AudioDeviceStop(device, reader)
            AudioDeviceDestroyIOProcID(device, reader)
        }
        reader = nil
        if device != .none { AudioHardwareDestroyAggregateDevice(device) }
        if tap != .none { AudioHardwareDestroyProcessTap(tap) }
        device = .none
        tap = .none
    }
}
#endif
