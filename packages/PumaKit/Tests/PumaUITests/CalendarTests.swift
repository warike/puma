import PumaCore
import PumaMocks
@testable import PumaUI
import Testing

@MainActor @Suite struct CalendarTests {
    /// macOS brings the app used before to the front after its question, and Puma has no Dock icon to come back by.
    @Test(arguments: [WindowsModel.Window.library, .meeting], [true, false])
    func theWindowComesBackAfterTheCalendarQuestion(window: WindowsModel.Window, allows: Bool) async {
        let bench = await Bench()
        bench.calendar.allows = allows
        var shown: [WindowsModel.Window] = []
        bench.app.windows.show(window, focus: true)
        bench.app.windows.onShow = { if $1 { shown.append($0) } }
        bench.app.agenda.connect()
        #expect(shown == [window])
        #expect(bench.app.agenda.isConnected == allows)
    }

    @Test func aWindowBroughtBackFromTheDockComesBackToo() async {
        let bench = await Bench()
        bench.app.windows.show(.library, focus: true)
        bench.app.windows.didHide(.library)
        bench.app.windows.didBecomeKey(.library)
        var shown: [WindowsModel.Window] = []
        bench.app.windows.onShow = { if $1 { shown.append($0) } }
        bench.app.agenda.connect()
        #expect(shown == [.library])
    }

    @Test func aConnectedCalendarAsksNothing() async {
        let bench = await Bench()
        bench.app.agenda.connect()
        var shown: [WindowsModel.Window] = []
        bench.app.windows.show(.library, focus: true)
        bench.app.windows.onShow = { if $1 { shown.append($0) } }
        bench.app.agenda.connect()
        #expect(shown.isEmpty)
    }
}
