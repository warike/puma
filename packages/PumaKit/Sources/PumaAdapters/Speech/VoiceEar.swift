import FluidAudio
import Foundation
import PumaCore

/// Tells voices apart in one side while it records. Each window of sound goes through the models as soon as it is
/// whole, at the same steps as the whole pass, so at the end only joining the windows is left. It keeps one window of
/// sound, and what the models found in each.
final class WindowEar: VoiceEar {
    private let sounds: AsyncStream<[Int16]>.Continuation
    private let reading: Task<Windows, any Error>
    private let sorting: VoiceSorting

    init(sorting: VoiceSorting) {
        let (stream, sounds) = AsyncStream.makeStream(of: [Int16].self, bufferingPolicy: .unbounded)
        self.sounds = sounds
        self.sorting = sorting
        reading = Task(priority: .utility) { try await Windows.read(stream, with: sorting) }
    }

    deinit {
        sounds.finish()
        reading.cancel()
    }

    func hear(_ sound: [Int16]) { sounds.yield(sound) }

    /// All it heard: once asked, it hears no more.
    func windows() async throws -> Windows {
        sounds.finish()
        return try await reading.value
    }
}

/// What the models found in each window of one side, unpacked as each comes, so that the end only joins them. The
/// weights of the frames are shared (`SharedFrames`).
struct Windows: Sendable {
    private(set) var features: [DiarizationFeatures] = []
    private(set) var starts: [TimeInterval] = []
    private(set) var heard = 0
    private var frames = SharedFrames()

    static func read(_ stream: AsyncStream<[Int16]>, with sorting: VoiceSorting) async throws -> Windows {
        let window = VoiceSorting.config.samplesPerWindow, step = VoiceSorting.config.samplesPerStep
        // `kept` begins at sample `from`.
        var windows = Windows(), kept: [Int16] = [], from = 0
        for await sound in stream {
            kept += sound
            windows.heard += sound.count
            while kept.count >= window {
                try await windows.add(kept.prefix(window), at: from, sorting)
                kept.removeFirst(step)
                from += step
            }
        }
        // The last windows run past the end, as in the whole pass.
        while from < windows.heard {
            try await windows.add(kept.prefix(window), at: from, sorting)
            kept.removeFirst(min(step, kept.count))
            from += step
        }
        return windows
    }

    private mutating func add(_ sound: ArraySlice<Int16>, at start: Int, _ sorting: VoiceSorting) async throws {
        features.append(try frames.unpack(await sorting.features(of: sound)))
        starts.append(Sound.seconds(start))
    }
}
