#if os(macOS)
import Foundation
import PumaCore

extension Benchmark {
    /// Only a call: the room from one file, the Mac's sound from another or silence, `times` over, after the dictations,
    /// as fast as `sounds.speed`. Prints each note and what it cost, and writes what each one measured to `out`.
    func calls(_ times: Int, call: URL?) async throws {
        app.start()
        await app.recorder.load()
        guard app.recorder.isReady else { fail("the models did not load") }
        for clip in dictations { _ = await dictate(clip) }
        var called: [Called] = []
        for run in 1...times {
            called.append(await take(long, call: call))
            app.windows.hide(.meeting)
            let one = called[run - 1]
            print(String(format: "  live words %.2f s late on average, %.2f s at worst, %.2f s in the last five minutes; %.1f %% of a core then",
                         one.liveLagMean ?? -1, one.liveLagMax ?? -1, one.liveLagLateMean ?? -1, one.cpuPercentLate))
            print("note \(run):\n\(one.text)")
        }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(called).write(to: out)
        print("wrote \(out.path)")
    }
}
#endif
