#if os(macOS)
import PumaCore
import PumaUI

extension Walk {
    /// Notetaker in the narrowest window, light and dark: its header's buttons keep their words.
    func narrowHeader() async {
        resize(.library, to: Metrics.libraryMinimum)
        app.library.page = .notetaker
        for theme in [Preferences.Theme.light, .dark] {
            app.preferences.theme = theme
            let dark = theme == .dark ? "-dark" : ""
            await pause(0.4)
            picture("30-notetaker-narrow\(dark)", .library)
        }
    }
}
#endif
