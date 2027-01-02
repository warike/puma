#if DEBUG
import Foundation
import PumaCore

/// A recording played as the microphone, at the speed of real sound, then silence until it is stopped. For the iPhone
/// simulator, whose microphone is the Mac's own: its tests speak through a file, never through the room. Only in a
/// build for development: a release build holds no stand-in.
public final class RecordedMicrophone: SoundSource {
    private let sound: [Float]
    private let lostAfter: Duration?
    private var playing: Task<Void, Never>?

    public convenience init(_ file: URL, lostAfter: Duration? = nil) throws {
        self.init(sound: try SoundFile.read(file), lostAfter: lostAfter)
    }

    /// `sound`: at the app's own rate. `lostAfter`: the microphone goes away that long after it starts, as one does when
    /// it is unplugged.
    public init(sound: [Float], lostAfter: Duration? = nil) {
        self.sound = sound
        self.lostAfter = lostAfter
    }

    public func start(onSound: @escaping @Sendable ([Float], Date) -> Void, onLost: @escaping @MainActor () -> Void) {
        let sound = sound, tenth = Self.tenth, began = Date(), lostAt = lostAfter.map { ContinuousClock.now + $0 }
        playing = Task.detached {
            var at = 0
            while !Task.isCancelled {
                try? await Task.sleep(until: .now + .milliseconds(100))
                guard !Task.isCancelled else { return }
                if let lostAt, ContinuousClock.now >= lostAt { return await onLost() }
                onSound(Self.piece(of: sound, at: at, count: tenth), began.addingTimeInterval(Sound.seconds(at)))
                at += tenth
            }
        }
    }

    public func stop() { playing?.cancel() }

    /// A tenth of a second of sound.
    static let tenth = max(1, Sound.rate / 10)

    /// `count` samples from `at`: what the recording has there, and silence past its end. Never out of its bounds,
    /// however short or empty it is.
    nonisolated static func piece(of sound: [Float], at: Int, count: Int) -> [Float] {
        let count = max(0, count), start = min(max(0, at), sound.count), end = start + min(count, sound.count - start)
        return Array(sound[start..<end]) + Array(repeating: 0, count: count - (end - start))
    }
}
#endif
