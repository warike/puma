import Foundation
import PumaCore
import PumaMocks
@testable import PumaUI
import Testing

/// A fresh phone writes titles and summaries with the phone's own model, when it has one.
@MainActor @Suite struct PhoneWriterTests {
    @Test func aFreshPhoneChoosesAppleSModel() async {
        let bench = await Bench(writing: ScriptedWriting(ready: [.mac]))
        PhoneApp(app: bench.app, line: HandKeyboard()).start()
        #expect(bench.app.preferences.writer == .mac)
    }

    @Test func withoutTheModelNoWriterIsChosen() async {
        let bench = await Bench(writing: ScriptedWriting(ready: []))
        PhoneApp(app: bench.app, line: HandKeyboard()).start()
        #expect(bench.app.preferences.writer == nil)
    }
}
