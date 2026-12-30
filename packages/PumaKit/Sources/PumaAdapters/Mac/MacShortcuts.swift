import AppKit
import Carbon.HIToolbox
import PumaCore

/// The keys of the app. Another dictation app may own fn and Opt+M: while it runs this app uses other keys, so one press
/// never starts both.
public final class MacShortcuts: ShortcutKeys {
    private static let dictationApps: Set = ["Wispr Flow"]

    private var actions: ShortcutActions?
    private var hotkeys: [Hotkey] = []
    private var fn: FnKey?
    private var escape: Hotkey?
    private var observers: [any NSObjectProtocol] = []

    public init() {}

    private var sharesKeys: Bool { NSWorkspace.shared.runningApplications.contains { $0.localizedName.map(Self.dictationApps.contains) == true } }

    public var names: ShortcutNames { ShortcutNames(dictate: fn == nil ? "Opt+D" : "fn", notetaker: sharesKeys ? "Opt+Shift+M" : "Opt+M", isShared: sharesKeys) }

    public func bind(_ actions: ShortcutActions) {
        self.actions = actions
        watchApps()
        actions.dictateUp()  // a key held now would lose its release with its handler
        hotkeys.forEach { $0.remove() }
        fn?.remove()
        let sharesKeys = sharesKeys
        hotkeys = [
            Hotkey(kVK_ANSI_D, optionKey, down: actions.dictateDown, up: actions.dictateUp),
            Hotkey(kVK_ANSI_M, sharesKeys ? optionKey | shiftKey : optionKey, down: actions.notetaker),
        ]
        fn = sharesKeys || !AXIsProcessTrusted() ? nil : FnKey(down: actions.dictateDown, up: actions.dictateUp, chord: actions.dictateChord)
    }

    public func catchEscape(_ action: (@MainActor () -> Void)?) {
        escape?.remove()
        escape = action.map { Hotkey(kVK_Escape, down: $0) }
    }

    private func watchApps() {
        guard observers.isEmpty else { return }
        let center = NSWorkspace.shared.notificationCenter
        observers = [NSWorkspace.didLaunchApplicationNotification, NSWorkspace.didTerminateApplicationNotification].map { name in
            center.addObserver(forName: name, object: nil, queue: .main) { [weak self] change in
                let app = (change.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication)?.localizedName
                MainActor.assumeIsolated { if let self, let app, Self.dictationApps.contains(app), let actions = self.actions { self.bind(actions) } }
            }
        }
    }
}
