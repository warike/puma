import AppKit
import PumaStartup
import PumaUI

/// Starts the app, and lets a recording finish before it quits.
@MainActor final class AppDelegate: NSObject, NSApplicationDelegate {
    private let app = Startup.app()
    private var shell: AppShell?

    func applicationDidFinishLaunching(_ notification: Notification) {
        shell = AppShell(app: app)
        app.start()
        Task { await app.recorder.load() }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        app.openLibrary()
        return false
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard app.isRecording else { return .terminateNow }
        Task {
            await app.finishRecording()
            sender.reply(toApplicationShouldTerminate: true)
        }
        return .terminateLater
    }
}

let delegate = AppDelegate()
NSApplication.shared.delegate = delegate
NSApplication.shared.setActivationPolicy(.accessory)
NSApplication.shared.run()
