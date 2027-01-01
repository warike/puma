#if os(macOS)
import PumaCore
import PumaUI

extension Walk {
    private static let tones: [(String, Toast)] = [
        ("success", Toast(.success, "Microphone on", line: "Press the key again to talk.")),
        ("warning", Toast(.warning, "Puma can't paste yet", line: "Your words are on the clipboard.", action: .init("Turn on") {}, isSticky: true)),
        ("danger", Toast(.danger, "The speech model didn't load", line: "Nothing was recorded.", action: .init("Try again") {}, isSticky: true)),
        ("plain", Toast(.plain, "No dictation yet")),
    ]

    /// Puma's one kind of alert. In the window in front, light and dark: each tone, a stack of three, and one above the bar
    /// to ask anything. Then, with no window in front, one alone where the cards of the pill appear, at the side and under
    /// the notch.
    func toasts() async {
        clearToasts()
        let place = app.preferences.place
        for theme in [Preferences.Theme.light, .dark] {
            app.preferences.theme = theme
            app.openLibrary(page: .home)
            app.windows.didBecomeKey(.library)
            for (tone, toast) in Self.tones {
                app.toasts.show(toast)
                await pause(0.8)
                check("the \(tone) toast stands in the window in front, not on the pill", app.island.panel != .toast(toast))
                picture("60-toast-\(tone)-\(theme.rawValue)", .library)
                clearToasts()
            }
            for (_, toast) in Self.tones.prefix(3).reversed() { app.toasts.show(toast) }
            await pause(0.8)
            check("three stand, the newest in front", app.toasts.all.count == 3)
            picture("61-toast-stack-\(theme.rawValue)", .library)
            clearToasts()
            app.library.page = .notetaker
            app.toasts.show(Toast(.warning, "Puma can't hear your Mac", line: "Turn on your Mac's sound for calls.", action: .init("Turn on") {}, isSticky: true))
            await pause(0.8)
            picture("62-toast-ask-\(theme.rawValue)", .library)
            clearToasts()
            app.windows.hide(.library)
        }
        app.preferences.theme = .light
        for side in [Preferences.Place.side, .notch] {
            app.preferences.place = side
            for (tone, toast) in Self.tones {
                app.toasts.show(toast)
                await pause(0.8)
                check("with no window in front the \(tone) toast stands where the cards appear", app.island.panel == .toast(toast))
                picture("63-toast-\(side == .side ? "side" : "notch")-\(tone)")
                clearToasts()
            }
        }
        app.preferences.place = place
        await pause(0.6)
    }

    /// The toast that stands on the pill, then none.
    func pictureOfToast(_ name: String, _ claim: String, titled title: String) {
        check(claim, app.island.panel == app.toasts.front.map { .toast($0) } && app.toasts.front?.title == title)
        picture(name)
        clearToasts()
    }

    func clearToasts() { for toast in app.toasts.all { app.toasts.dismiss(toast.id) } }
}
#endif
