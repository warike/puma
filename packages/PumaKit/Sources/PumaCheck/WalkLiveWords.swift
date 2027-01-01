#if os(macOS)
import PumaCore
import PumaUI

extension Walk {
    /// Live text on: nothing beside the moving bars until there are words, then the words right against the pill or in
    /// the notch, at the left and the right, light and dark.
    func liveWords() async {
        app.preferences.liveText = true
        for (place, side, name) in [(Preferences.Place.notch, Preferences.Side.left, "notch"), (.side, .left, "left"), (.side, .right, "right")] {
            app.preferences.place = place
            app.preferences.drop(at: side, height: 0.5)
            for theme in [Preferences.Theme.light, .dark] {
                app.preferences.theme = theme
                await speak(in: "45-live-\(name)-\(theme.rawValue)", name)
            }
        }
        app.preferences.liveText = false
        app.preferences.theme = .light
        app.preferences.place = .side
        app.preferences.drop(at: .left, height: 0.5)
        await pause(0.5)
    }

    private func speak(in picture: String, _ name: String) async {
        app.dictation.begin()
        await pause(0.5)
        let heard = !Word.join(app.recorder.live[.room] ?? []).isEmpty
        check("before the first words nothing stands beside the bars (\(name))", !heard && app.island.panel == .none)
        self.picture(picture + "-quiet")
        check("then the words stand there (\(name))", await wait(10) { if case .words = app.island.panel { true } else { false } })
        await pause(1)
        self.picture(picture)
        app.dictation.cancel()
        await pause(0.8)
    }
}
#endif
