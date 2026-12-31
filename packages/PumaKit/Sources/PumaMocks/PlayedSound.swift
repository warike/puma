import Foundation
import PumaCore

/// Plays sound at the speed of real sound or faster, a tenth of a second at a time, then silence. Off the main actor,
/// like a microphone: work on the main actor must not hold the sound back, or the reader takes the delay for a gap and
/// puts silence into the speech.
public final class PlayedSound: SoundSource {
    private let count: Int
    private let speed: Double
    private let piece: @Sendable (Range<Int>) -> [Float]
    private var player: Task<Void, Never>?

    public convenience init(_ sound: [Float]) { self.init(count: sound.count) { Array(sound[$0]) } }

    /// `count` samples, read a `piece` at a time, `speed` times as fast as real sound. Each piece is heard by the clock
    /// of the sound, right after the one before, however fast it plays.
    public init(count: Int, speed: Double = 1, piece: @escaping @Sendable (Range<Int>) -> [Float]) {
        (self.count, self.speed, self.piece) = (count, speed, piece)
    }

    public func start(onSound: @escaping @Sendable ([Float], Date) -> Void, onLost: @escaping @MainActor () -> Void) {
        let step = Sound.rate / 10, heard = Date()
        player = Task.detached { [count, speed, piece] in
            let clock = ContinuousClock(), began = clock.now
            for part in 0... {
                try? await clock.sleep(until: began + .milliseconds(100 * (part + 1)) / speed)
                if Task.isCancelled { return }
                let start = min(part * step, count), sound = piece(start..<min(start + step, count))
                onSound(sound + [Float](repeating: 0, count: step - sound.count), heard + Sound.seconds(part * step))
            }
        }
    }

    public func stop() { player?.cancel() }
}
