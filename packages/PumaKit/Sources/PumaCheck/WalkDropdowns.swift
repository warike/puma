import PumaCore
import PumaUI

extension Walk {
    /// Microphones with names longer than a dropdown is wide, all made up.
    private static let longMicrophones = [
        "Conference room array microphone with echo cancelling", "Studio condenser microphone on the second input", "Headset of the meeting room by the window",
        "Camera microphone of the external display on the left", "Virtual microphone of a screen recording app", "Lapel microphone, wireless receiver two",
        "Podcast microphone through the audio interface", "Built-in microphone of the docked laptop with its lid closed",
    ].enumerated().map { MicrophoneChoice(id: "made-up-\($0.offset)", name: $0.element) }

    /// Every dropdown of Settings closed and open, in light and dark, and a long list of long names that scrolls within
    /// itself. Each list is drawn above the page, and a click beside it closes it.
    func dropdowns() async {
        let before = app.preferences.theme
        sounds.microphones = Self.longMicrophones
        for theme in [Preferences.Theme.light, .dark] {
            app.preferences.theme = theme
            for (page, names) in [(LibraryModel.Settings.general, ["Microphone", "Languages", "Controls", "Theme"]), (.summaries, ["Who writes summaries"])] {
                app.library.settings = page
                await pause(0.4)
                picture("36-dropdowns-\(page.rawValue)-\(theme.rawValue)", .library)
                for name in names { await open(name, as: "36-dropdown-\(name.lowercased().replacingOccurrences(of: " ", with: "-"))-\(theme.rawValue)") }
            }
        }
        sounds.microphones = []
        app.preferences.theme = before
    }

    private func open(_ name: String, as picture: String) async {
        dropdowns(.library)?.open = name
        await pause(0.4)
        self.picture(picture, .library)
        clickAside(in: .library)
        check("a click beside the list of \(name) closes it", await wait(1) { dropdowns(.library)?.open == nil })
    }
}
