import Foundation
import PumaCore

extension Benchmark {
    /// Only the call, `times` times over, after the dictations: what each note says.
    func calls(_ times: Int) async {
        app.start()
        await app.recorder.load()
        guard app.recorder.isReady else { fail("the models did not load") }
        for clip in dictations { _ = await dictate(clip) }
        for run in 1...times {
            let called = await take(long)
            app.windows.hide(.meeting)
            print("CALL \(run): \(called.text.replacingOccurrences(of: "\n", with: " | "))")
        }
    }
}
