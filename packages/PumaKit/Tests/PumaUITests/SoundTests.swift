import Foundation
import PumaCore
import PumaMocks
import Testing

/// The bench plays a file as the microphone. Work on the main actor, as when the call's window opens, must not hold
/// the sound back: the reader would take the delay for a gap, put silence into the first word, and the note would
/// start "The garlic button" or not at all.
@MainActor @Suite struct PlayedSoundTests {
    @Test func aBusyMainActorDoesNotHoldTheSoundBack() async throws {
        let arrived = Arrivals(), clock = ContinuousClock(), failsAt = clock.now + .seconds(30)
        let played = PlayedSound([Float](repeating: 0.3, count: Sound.rate))
        played.start(onSound: { _, _ in arrived.add() }, onLost: {})
        // The main actor stays busy, as it is while a window is put together, until three tenths came. Sound that
        // waited for the main actor would never come, and the test fails at the long limit instead.
        while arrived.count < 3, clock.now < failsAt {}
        played.stop()
        #expect(arrived.count >= 3)
    }
}

/// How many tenths of a second came in. `lock` guards `tenths`: the sound comes from another thread.
private final class Arrivals: @unchecked Sendable {
    private let lock = NSLock()
    private var tenths = 0
    func add() { lock.withLock { tenths += 1 } }
    var count: Int { lock.withLock { tenths } }
}
