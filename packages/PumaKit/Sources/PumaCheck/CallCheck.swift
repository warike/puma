import Foundation
import PumaCore

extension Benchmark {
    /// Only a call: the room from one file, the Mac's sound from another or silence, `times` over, after the dictations.
    /// Prints each note and writes what each one measured to `out`.
    func calls(_ times: Int, call: URL?) async throws {
        app.start()
        await app.recorder.load()
        guard app.recorder.isReady else { fail("the models did not load") }
        for clip in dictations { _ = await dictate(clip) }
        var called: [Called] = []
        for run in 1...times {
            called.append(await take(long, call: call))
            app.windows.hide(.meeting)
            print("note \(run):\n\(called[run - 1].text)")
        }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(called).write(to: out)
        print("wrote \(out.path)")
    }
}
