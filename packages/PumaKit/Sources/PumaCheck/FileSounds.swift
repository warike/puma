import Foundation
import PumaAdapters
import PumaCore

/// Plays files as the microphone and as the Mac's sound, at the speed of real sound.
@MainActor final class FileSounds: SoundSources {
    let microphones: [MicrophoneChoice] = []
    /// What each side hears next; a side without a file hears silence.
    var files: [Side: URL]

    init(room: URL) { files = [.room: room] }

    func source(for side: Side, microphone: String?) throws -> any SoundSource {
        FileSource(try files[side].map(SoundFile.read) ?? [])
    }
}

@MainActor private final class FileSource: SoundSource {
    private let sound: [Float]
    private var player: Task<Void, Never>?

    init(_ sound: [Float]) { self.sound = sound }

    func start(onSound: @escaping @Sendable ([Float]) -> Void, onLost: @escaping @MainActor () -> Void) {
        let step = Sound.rate / 10
        player = Task { [sound] in
            let clock = ContinuousClock(), began = clock.now
            for part in 0... {
                try? await clock.sleep(until: began + .milliseconds(100 * (part + 1)))
                if Task.isCancelled { return }
                let start = min(part * step, sound.count), piece = sound[start..<min(start + step, sound.count)]
                onSound(piece + [Float](repeating: 0, count: step - piece.count))
            }
        }
    }

    func stop() { player?.cancel() }
}
