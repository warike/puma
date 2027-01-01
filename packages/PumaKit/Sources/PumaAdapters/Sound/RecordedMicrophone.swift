import Foundation
import PumaCore

/// A recording played as the microphone, at the speed of real sound, then silence until it is stopped. For the iPhone
/// simulator, whose microphone is the Mac's own: its tests speak through a file, never through the room.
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
        let sound = sound, tenth = Sound.rate / 10, began = Date(), lostAt = lostAfter.map { ContinuousClock.now + $0 }
        playing = Task.detached {
            for at in stride(from: 0, to: Int.max, by: tenth) {
                try? await Task.sleep(until: .now + .milliseconds(100))
                guard !Task.isCancelled else { return }
                if let lostAt, ContinuousClock.now >= lostAt { return await onLost() }
                let heard = Array(sound[min(at, sound.count)..<min(at + tenth, sound.count)])
                onSound(heard + Array(repeating: 0, count: tenth - heard.count), began.addingTimeInterval(Sound.seconds(at)))
            }
        }
    }

    public func stop() { playing?.cancel() }
}
