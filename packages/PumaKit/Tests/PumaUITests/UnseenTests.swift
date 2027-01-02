#if os(macOS)
import AppKit
@testable import PumaUI
import Testing

/// Nothing a test makes reaches the person at the Mac: no window of it shows, takes a click, or stands in Mission
/// Control, the window cycle or the Window menu, and the process is no app of theirs, out of the Dock and the app switcher.
@MainActor @Suite struct UnseenTests {
    /// Every window the tests make, each as they make it: the island and both pages of the Mac, the phone's, a plain one.
    @Test func noWindowOfATestCanBeSeenOrReached() async {
        let mac = await Stage(.home), phone = await Stage(.phoneNotes)
        mac.app.windows.show(.meeting)
        let plain = Unseen.window(size: CGSize(width: 200, height: 100))
        plain.orderFrontRegardless()
        defer {
            [mac, phone].forEach { $0.leave() }
            plain.close()
        }
        let shown = NSApp.windows.filter(\.isVisible)
        #expect(shown.contains(plain) && shown.contains { $0 is PageWindow } && shown.contains { $0 is FloatingPanel }, "the windows of the test are not all there")
        for window in shown {
            #expect(Self.reach(of: window).isEmpty, "\(type(of: window)) at \(window.frame): \(Self.reach(of: window).joined(separator: ", "))")
        }
    }

    /// The tests run as no app of the person's: not in the Dock, the app switcher, or the front.
    @Test func theTestsRunAsNoAppOfThePersons() {
        _ = Unseen.window(size: CGSize(width: 10, height: 10))
        #expect(NSApplication.shared.activationPolicy() != .regular)
    }

    /// How a person could see or reach the window: empty when they cannot. The app's own windows stay where it puts them
    /// (`Unseen.hide`); a plain one stands off every screen too.
    private static func reach(of window: NSWindow) -> [String] {
        let behaviour = window.collectionBehavior, isTheApps = window is PageWindow || window is FloatingPanel
        let screens = NSScreen.screens.map(\.frame)
        return [
            window.alphaValue > 0 ? "shows" : nil,
            window.ignoresMouseEvents ? nil : "takes a click",
            behaviour.contains(.transient) ? nil : "stands in Mission Control",
            behaviour.contains(.ignoresCycle) ? nil : "is in the window cycle",
            behaviour.contains(.canJoinAllSpaces) ? "is on every space" : nil,
            window.isExcludedFromWindowsMenu ? nil : "is in the Window menu",
            !isTheApps && screens.contains { $0.intersects(window.frame) } ? "stands on a screen" : nil,
        ].compactMap(\.self)
    }
}
#endif
