#if os(macOS)
import AppKit
import Carbon.HIToolbox
import PumaCore

/// The keys of the app. Another dictation app may own fn and Opt+M: while it runs the rules of `ShortcutMap` leave them
/// to it, so one press never starts both; this says when it comes or goes.
public final class MacShortcuts: ShortcutKeys {
    private static let dictationApps: Set = ["Wispr Flow"]
    /// The names of the keys that are only modifiers, pressed alone while a field listens.
    private static let modifierNames = [54: "Cmd", 55: "Cmd", 56: "Shift", 60: "Shift", 58: "Opt", 61: "Opt", 59: "Ctrl", 62: "Ctrl", 57: "Caps Lock"]

    private var actions: ShortcutActions?
    private var keys: [ShortcutAction: [Shortcut]] = [:]
    private var hotkeys: [Hotkey] = []
    private var fn: FnKey?
    private var cancel: (@MainActor () -> Void)?
    private var cancels: [Hotkey] = []
    private var observers: [any NSObjectProtocol] = []
    private var listening: Listening?

    /// A field that waits for the next key: what it hands it to, and what it watches meanwhile.
    private struct Listening {
        let heard: @MainActor (Shortcut?) -> Void
        var monitor: Any?
        var leaving: (any NSObjectProtocol)?
        /// A modifier went down with no key yet: fn, or another, by its code.
        var modifier: Int?
    }

    public init() {}

    private var sharesKeys: Bool { NSWorkspace.shared.runningApplications.contains { $0.localizedName.map(Self.dictationApps.contains) == true } }

    public var mac: ShortcutMap.Mac { ShortcutMap.Mac(hasFn: AXIsProcessTrusted(), sharesKeys: sharesKeys) }

    public func bind(_ keys: [ShortcutAction: [Shortcut]], to actions: ShortcutActions) -> Set<Shortcut> {
        self.keys = keys
        self.actions = actions
        watchApps()
        return listening == nil ? register() : []
    }

    public func catchEscape(_ action: (@MainActor () -> Void)?) {
        cancel = action
        cancels.forEach { $0.remove() }
        cancels = []
        guard let action, listening == nil else { return }
        cancels = (keys[.cancel] ?? []).compactMap { Hotkey($0, down: action) }
    }

    /// Registers every key but Cancel's, and gives back the ones macOS refused.
    private func register() -> Set<Shortcut> {
        actions?.up(.pushToTalk)  // a key held now would lose its release with its handler
        unregister()
        guard let actions else { return [] }
        var refused: Set<Shortcut> = []
        for (action, shortcuts) in keys where action != .cancel {
            for shortcut in shortcuts {
                let down: @MainActor () -> Void = { actions.down(action) }, up: @MainActor () -> Void = { actions.up(action) }
                if shortcut == .fn { fn = FnKey(down: down, up: up, chord: actions.chord) } else if let key = Hotkey(shortcut, down: down, up: up) { hotkeys.append(key) } else {
                    refused.insert(shortcut)
                }
            }
        }
        // Cancel's keys are taken only while dictating: tried now, so one macOS refuses is known before it is needed.
        for shortcut in keys[.cancel] ?? [] {
            if let key = Hotkey(shortcut, down: {}) { key.remove() } else { refused.insert(shortcut) }
        }
        catchEscape(cancel)
        return refused
    }

    private func unregister() {
        hotkeys.forEach { $0.remove() }
        hotkeys = []
        fn?.remove()
        fn = nil
        cancels.forEach { $0.remove() }
        cancels = []
    }

    // MARK: Listening for a new key

    public func listen(_ heard: @escaping @MainActor (Shortcut?) -> Void) {
        stopListening()
        actions?.up(.pushToTalk)
        unregister()
        var listening = Listening(heard: heard)
        listening.monitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .flagsChanged]) { [weak self] event in
            MainActor.assumeIsolated { self?.hear(event) }
            return nil
        }
        listening.leaving = NotificationCenter.default.addObserver(forName: NSApplication.didResignActiveNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.finish(with: nil) }
        }
        self.listening = listening
    }

    public func stopListening() {
        guard let listening else { return }
        end(listening)
        _ = register()
    }

    private func hear(_ event: NSEvent) {
        let code = Int(event.keyCode), flags = event.modifierFlags, modifiers = Shortcut.Modifiers(macFlags: flags.rawValue)
        switch event.type {
        case .keyDown:
            if code == kVK_Escape, modifiers.isEmpty { return finish(with: nil) }
            let name = Shortcut.name(ofCode: code) ?? event.characters(byApplyingModifiers: [])?.uppercased() ?? "?"
            finish(with: .code(code, name.isEmpty ? "?" : name, modifiers))
        default:
            let isDown = code == kVK_Function ? flags.contains(.function) : !modifiers.isEmpty
            if isDown {
                listening?.modifier = code
                return
            }
            // Let go with no key between: fn alone is a shortcut; another modifier alone is told why it is not.
            guard let pressed = listening?.modifier else { return }
            finish(with: pressed == kVK_Function ? .fn : .code(pressed, Self.modifierNames[pressed] ?? "?", modifiers))
        }
    }

    private func finish(with shortcut: Shortcut?) {
        guard let listening else { return }
        end(listening)
        _ = register()
        listening.heard(shortcut)
    }

    private func end(_ listening: Listening) {
        if let monitor = listening.monitor { NSEvent.removeMonitor(monitor) }
        if let leaving = listening.leaving { NotificationCenter.default.removeObserver(leaving) }
        self.listening = nil
    }

    private func watchApps() {
        guard observers.isEmpty else { return }
        let center = NSWorkspace.shared.notificationCenter
        observers = [NSWorkspace.didLaunchApplicationNotification, NSWorkspace.didTerminateApplicationNotification].map { name in
            center.addObserver(forName: name, object: nil, queue: .main) { [weak self] change in
                let app = (change.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication)?.localizedName
                MainActor.assumeIsolated { if let app, Self.dictationApps.contains(app) { self?.actions?.changed() } }
            }
        }
    }
}
#endif
