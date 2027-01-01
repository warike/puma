#if os(iOS)
import Foundation
import PumaAdapters
import PumaCore
import PumaUI

/// Builds the app and the keyboard on the iPhone and the iPad: the one place that knows every module.
@MainActor public enum PhoneStartup {
    /// The folder the app and the keyboard share. Each writes its own file in it (ADR 0005).
    public static let group = "group.tech.warike.puma"

    /// `soundFile`: a recording the simulator hears instead of the room, and `lostAfter`: when that microphone goes away.
    /// Only in a build for development.
    public static func app(soundFile: URL? = nil, lostAfter: Duration? = nil) -> PhoneApp {
        let store = UserDefaults.standard, line = FileKeyboardLine(folder: shared), models = Bundle.main.bundleURL.appendingPathComponent("models")
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let sounds = PhoneSound(file: soundFile, lostAfter: lostAfter)
        let services = Services(speech: SpeechEngine(models: models), sounds: sounds, sorter: VoiceSorting(models: models.appendingPathComponent("speakers")),
                                writing: PhoneWriting(), store: NoteFolder(support.appendingPathComponent("Puma/notes")), calendar: NoCalendar(),
                                calls: NoCalls(), typer: KeyboardTyper(line: line) { Clipboard.copy($0) }, keys: NoShortcuts(),
                                access: PhoneAccess(hearsFile: soundFile != nil), signIn: NoSignIn(), meaning: MacMeaning())
        let preferences = Preferences(store: store)
        preferences.hearsMac = false
        return PhoneApp(app: AppModel(services: services, preferences: preferences), line: line, keepOn: { sounds.keepOn(until: $0) }, inputIsOn: { sounds.isOn })
    }

    /// The keyboard's model. `open`: opens Puma; only the keyboard's own view can.
    public static func keyboard(open: @escaping @MainActor () -> Void) -> KeyboardModel {
        KeyboardModel(link: FileAppLink(folder: shared, open: open))
    }

    private static var shared: URL {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group) ?? FileManager.default.temporaryDirectory
    }
}
#endif
