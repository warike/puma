#if os(macOS)
import PumaCore
import PumaUI

extension Walk {
    /// The row in Settings, the sheet of shortcuts in each of its states, and the pill naming the keys that were chosen,
    /// light and dark.
    func shortcuts() async {
        let optM = Shortcut.code(Shortcut.m, "M", [.option]), keyboard = app.keyboard
        // The meeting of the library's step would stand on the pill instead of its names.
        calendar.show([])
        app.island.closeCard()
        clearToasts()
        for theme in [Preferences.Theme.light, .dark] {
            let suffix = theme == .dark ? "-dark" : ""
            app.preferences.theme = theme
            app.openLibrary(settings: .general)
            await pause(0.6)
            check("the Shortcuts row is one short line with the key", app.shortcuts.holdAndSpeak == "Hold fn and speak")
            picture("50-shortcuts-row\(suffix)", .library)
            keyboard.isShown = true
            // The person clicked into the window: its toasts stand in its corner.
            app.windows.didBecomeKey(.library)
            await pause(0.6)
            picture("51-shortcuts\(suffix)", .library)
            keyboard.listen(for: .init(.pushToTalk, .fn))
            await pause(0.4)
            check("a field that listens turns the keys off", keys.isListening)
            picture("52-shortcuts-listening\(suffix)", .library)
            keys.press(nil)
            check("Escape leaves it as it was", keyboard.listening == nil && app.preferences.shortcuts == ShortcutMap())
            keyboard.listen(for: .init(.pasteLast, nil))
            keys.press(optM)
            await pause(0.4)
            check("a key of another action is refused with its reason", keyboard.refusal?.words == "Start Notetaker has it")
            picture("53-shortcuts-refused\(suffix)", .library)
            keyboard.listen(for: .init(.pushToTalk, .fn))
            keys.press(.code(49, "Space", [.control, .option]))
            keyboard.listen(for: .init(.notetaker, optM))
            keys.press(.code(45, "N", [.control, .option]))
            await pause(0.4)
            check("a key that may be had is saved and bound", app.toasts.front?.title == "Shortcut saved" && keys.bound[.notetaker] == [.code(45, "N", [.control, .option])])
            picture("54-shortcuts-saved\(suffix)", .library)
            keyboard.isShown = false
            app.library.settings = nil
            app.windows.hide(.library)
            clearToasts()
            app.island.point(isInside: true)
            await pause(1.2)
            check("the pill names the keys that were chosen", app.shortcuts == ShortcutNames(dictate: "Ctrl+Opt+Space", notetaker: "Ctrl+Opt+N"))
            picture("55-pill-keys\(suffix)")
            app.island.point(isInside: false)
            await pause(1.2)
            keyboard.reset()
            clearToasts()
        }
        app.preferences.theme = .light
    }
}
#endif
