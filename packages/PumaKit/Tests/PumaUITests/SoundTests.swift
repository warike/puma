import Foundation
import PumaCore
import PumaMocks
import Testing

/// The bench plays a file as the microphone. Work on the main actor, as when the call's window opens, must not hold
/// the sound back: the reader would take the delay for a gap, put silence into the first word, and the note would
/// start "The garlic button" or not at all.
@MainActor @Suite struct PlayedSoundTests {
    @Test func aBusyMainActorDoesNotHoldTheSoundBack() async throws {
        let arrived = Arrivals(), clock = ContinuousClock(), began = clock.now
        let played = PlayedSound([Float](repeating: 0.3, count: Sound.rate))
        played.start(onSound: { _, _ in arrived.add((clock.now - began)) }, onLost: {})
        // The main actor is busy for 0.6 s, as it is while a window is put together.
        while clock.now < began + .seconds(0.6) {}
        try await Task.sleep(for: .seconds(0.3))
        played.stop()
        let times = arrived.all
        // The third tenth is due at 0.3 s: it comes on time, not with the others when the main actor is free.
        #expect(times.count >= 7)
        #expect(times.count >= 3 && times[2] < .seconds(0.45))
    }
}

/// When each tenth of a second came in. `lock` guards `times`: the sound comes from another thread.
private final class Arrivals: @unchecked Sendable {
    private let lock = NSLock()
    private var times: [Duration] = []
    func add(_ time: Duration) { lock.withLock { times.append(time) } }
    var all: [Duration] { lock.withLock { times } }
}
