import Foundation
import PumaAdapters
import PumaCore
import PumaMocks

/// Plays files as the microphone and as the Mac's sound, at the speed of real sound.
@MainActor final class FileSounds: SoundSources {
    let microphones: [MicrophoneChoice] = []
    /// What each side hears next; a side without a file hears silence.
    var files: [Side: URL]

    init(room: URL) { files = [.room: room] }

    func source(for side: Side, microphone: String?) throws -> any SoundSource {
        PlayedSound(try files[side].map(SoundFile.read) ?? [])
    }
}
