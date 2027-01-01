import Foundation
import PumaCore
import Testing

/// What one rebuild of the live turns costs, every 0.4 s while a call records, as the call grows: invented words at
/// the pace of the bench call, about 130 a minute over the two sides. Off unless `PUMA_LIVE_BENCH` is set:
/// `PUMA_LIVE_BENCH=9 swift test -c release --filter LiveTurnsBench`, for 9 runs at each length.
private let runs = Int(ProcessInfo.processInfo.environment["PUMA_LIVE_BENCH"] ?? "") ?? 0

@Suite struct LiveTurnsBench {
    @Test(.enabled(if: runs > 0)) func aRebuildAsTheCallGrows() {
        let clock = ContinuousClock()
        for minutes in [10, 30, 60, 120] {
            let (room, call) = Self.call(minutes: minutes)
            var live = LiveTurns()
            // As it came in, ten seconds at a time.
            for second in stride(from: 10.0, to: Double(minutes) * 60, by: 10) {
                _ = live.turns(room: room.filter { $0.start < second }, call: call.filter { $0.start < second })
            }
            for (name, rebuild) in [("all", { Transcript.turns(room: room, call: call).count }), ("live", { live.turns(room: room, call: call).count })] {
                var times: [Double] = [], turns = 0
                for _ in 0..<runs {
                    let took = clock.measure { turns = rebuild() }
                    times.append(Double(took.components.attoseconds) / 1e15 + Double(took.components.seconds) * 1e3)
                }
                times.sort()
                print(String(format: "BENCH %@ turns %3d min words %5d turns %4d ms median %.3f min %.3f max %.3f", name, minutes,
                             room.count + call.count, turns, times[times.count / 2], times[0], times[times.count - 1]))
            }
        }
    }

    /// Sentences of twelve words, a side at a time, a third of a second a word, with the last few still unsure.
    static func call(minutes: Int) -> (room: [Word], call: [Word]) {
        var room: [Word] = [], call: [Word] = [], at = 0.0, side = 0
        while at < Double(minutes) * 60 {
            let sentence = (0..<12).map { index in
                Word(index == 11 ? "word\(index)." : "word\(index)", start: at + Double(index) * 0.4, end: at + Double(index) * 0.4 + 0.3)
            }
            if side.isMultiple(of: 2) { room += sentence } else { call += sentence }
            at += 12 * 0.4 + 0.6
            side += Int(at) % 3 == 0 ? 1 : 0
        }
        call = call.enumerated().map { $0.offset >= call.count - 4 ? $0.element.marked(unsure: true) : $0.element }
        return (room, call)
    }
}
