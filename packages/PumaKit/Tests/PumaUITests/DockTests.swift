@testable import PumaUI
import Testing

@MainActor @Suite struct DockTests {
    @Test func aClickInTheDockOpensTheMainWindow() async {
        let bench = await Bench()
        bench.app.comeToFront()
        #expect(bench.app.windows.shown == [.library])
    }

    /// A note that came up with a call was never clicked, so it is not the last one the person was in.
    @Test(arguments: [true, false]) func aClickInTheDockBringsBackTheOpenNote(wasClicked: Bool) async {
        let bench = await Bench()
        bench.app.windows.show(.meeting, focus: wasClicked)
        var shown: [WindowsModel.Window] = []
        bench.app.windows.onShow = { if $1 { shown.append($0) } }
        bench.app.comeToFront()
        #expect(shown == [.meeting])
    }
}
