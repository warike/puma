#if os(macOS)
import Darwin
import Foundation
import Observation
import PumaCore
@testable import PumaUI
import Testing

/// What the pointer costs the island, measured on moves made up here, never on the person's pointer. It builds the window
/// unseen. Off unless `PUMA_POINTER_BENCH` is set: `PUMA_POINTER_BENCH=5 swift test --filter PointerBench`, for 5 runs.
private let runs = Int(ProcessInfo.processInfo.environment["PUMA_POINTER_BENCH"] ?? "") ?? 0

@MainActor @Suite(.serialized) struct PointerBench {
    @Test(.enabled(if: runs > 0)) func movesOfThePointer() async throws {
        print("BENCH place stream moves cpu_ms main_ms idle_ms allocs changes tight_ns")
        for place in [Preferences.Place.side, .notch] {
            for stream in [Stream.far, .mixed] {
                for _ in 0..<runs { try await run(place: place, stream: stream) }
            }
        }
    }

    enum Stream: String { case far, mixed }

    private func run(place: Preferences.Place, stream: Stream) async throws {
        let bench = await Bench()
        bench.app.preferences.place = place
        let window = IslandWindow(app: bench.app, isUnseen: true, room: nil)
        defer { window.panel.close() }
        try await Task.sleep(for: .milliseconds(200))
        let points = Moves(frame: window.panel.frame, place: place).make(1_000, nearEvery: stream == .far ? nil : 10)
        let changes = Changes(bench.app)
        let idle = try await paced(count: points.count) { _ in }
        changes.count = 0
        Allocations.start()
        let busy = try await paced(count: points.count) { window.look(at: points[$0]) }
        let allocations = Allocations.stop()
        try await Task.sleep(for: .milliseconds(100))
        let seen = changes.count
        // Back to back, far only: what one move costs the main thread with nothing else in the way.
        let far = Moves(frame: window.panel.frame, place: place).make(100_000, nearEvery: nil), start = Self.threadNanos()
        for point in far { window.look(at: point) }
        let tight = Double(Self.threadNanos() - start) / Double(far.count)
        print(String(format: "BENCH %@ %@ %d %.2f %.2f %.2f %d %d %.0f", place.rawValue, stream.rawValue, points.count, busy.process - idle.process,
                     busy.main, idle.process, allocations, seen, tight))
    }

    /// Moves at about 120 a second, with bursts at 240 as on a ProMotion screen. CPU time of the whole process and of the
    /// main thread, in ms.
    private func paced(count: Int, _ move: (Int) -> Void) async throws -> (process: Double, main: Double) {
        let clock = ContinuousClock(), began = clock.now, process = Self.processNanos(), main = Self.threadNanos()
        var at = began
        for index in 0..<count {
            at = at.advanced(by: .microseconds(index % 200 < 40 ? 4_167 : 8_333))
            try await Task.sleep(until: at, tolerance: .microseconds(500), clock: clock)
            move(index)
        }
        return (Double(Self.processNanos() - process) / 1e6, Double(Self.threadNanos() - main) / 1e6)
    }

    private static func threadNanos() -> UInt64 { clock_gettime_nsec_np(CLOCK_THREAD_CPUTIME_ID) }
    private static func processNanos() -> UInt64 { clock_gettime_nsec_np(CLOCK_PROCESS_CPUTIME_ID) }
}

/// Points far from the island, and now and then a visit of ten moves near it.
private struct Moves {
    let frame: CGRect
    let place: Preferences.Place
    private static let screen = CGRect(x: 0, y: 0, width: 1_728, height: 1_117)

    func make(_ count: Int, nearEvery: Int?) -> [CGPoint] {
        var random = SplitMix(seed: 7), points: [CGPoint] = []
        points.reserveCapacity(count)
        while points.count < count {
            if let nearEvery, random.next() % UInt64(nearEvery) == 0 {
                for _ in 0..<10 { points.append(near(&random)) }
            } else {
                points.append(far(&random))
            }
        }
        return Array(points.prefix(count))
    }

    private func far(_ random: inout SplitMix) -> CGPoint {
        while true {
            let point = CGPoint(x: random.unit * Self.screen.width, y: random.unit * Self.screen.height)
            if !frame.insetBy(dx: -200, dy: -200).contains(point) { return point }
        }
    }

    private func near(_ random: inout SplitMix) -> CGPoint {
        switch place {
        case .side: CGPoint(x: frame.minX + random.unit * 50, y: frame.midY + (random.unit - 0.5) * 120)
        case .notch: CGPoint(x: frame.midX + (random.unit - 0.5) * 400, y: frame.maxY - random.unit * 80)
        }
    }
}

private struct SplitMix {
    var seed: UInt64
    mutating func next() -> UInt64 {
        seed &+= 0x9E37_79B9_7F4A_7C15
        var z = seed
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE5_E9B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
    var unit: Double { mutating get { Double(next() >> 11) / Double(1 << 53) } }
}

/// How many times what the island shows changed: each is an update of its view.
@MainActor private final class Changes {
    var count = 0
    private let app: AppModel

    init(_ app: AppModel) {
        self.app = app
        watch()
    }

    private func watch() {
        withObservationTracking {
            _ = (app.island.wings, app.island.panel, app.island.isPointed, app.island.pointed, app.preferences.place, app.side)
        } onChange: { [weak self] in
            Task { @MainActor in
                self?.count += 1
                self?.watch()
            }
        }
    }
}

/// Counts the allocations of the main thread through the hook that malloc offers its stack logger.
enum Allocations {
    typealias Logger = @convention(c) (UInt32, UInt, UInt, UInt, UInt, UInt32) -> Void
    // lint:allow unchecked-sendable-doc written by the main thread only, read after the hook is gone
    nonisolated(unsafe) static var count = 0
    // lint:allow unchecked-sendable-doc set once, at the first use
    nonisolated(unsafe) private static let hook = dlsym(UnsafeMutableRawPointer(bitPattern: -2), "malloc_logger")?.assumingMemoryBound(to: Logger?.self)

    static func start() {
        count = 0
        hook?.pointee = { type, _, _, _, _, _ in
            if type & 2 != 0, pthread_main_np() != 0 { Allocations.count += 1 }
        }
    }

    static func stop() -> Int {
        hook?.pointee = nil
        return count
    }
}
#endif
