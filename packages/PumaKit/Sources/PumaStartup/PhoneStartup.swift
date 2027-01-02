#if os(iOS)
import Foundation
import PumaAdapters
import PumaCore
import PumaLink
import PumaUI

/// Builds the app and the keyboard on the iPhone and the iPad: the one place that knows every module.
@MainActor public enum PhoneStartup {
    /// `soundFile`: a recording the simulator hears instead of the room, and `lostAfter`: when that microphone goes away.
    /// Only in a build for development: a release build hears the room, and has no stand-in.
    public static func app(soundFile: URL? = nil, lostAfter: Duration? = nil) -> PhoneApp {
        let store = UserDefaults.standard, line = FileKeyboardLine(folder: SharedFolder.url), models = Bundle.main.bundleURL.appendingPathComponent("models")
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let preferences = Preferences(store: store)
        preferences.hearsMac = false
        #if DEBUG
        let sounds = PhoneSound(file: soundFile, lostAfter: lostAfter) { preferences.builtInMicrophone }, hearsFile = soundFile != nil
        #else
        let sounds = PhoneSound { preferences.builtInMicrophone }, hearsFile = false
        #endif
        let services = Services(speech: SpeechEngine(models: models), sounds: sounds, sorter: VoiceSorting(models: models.appendingPathComponent("speakers")),
                                writing: PhoneWriting(), store: NoteFolder(support.appendingPathComponent("Puma/notes")), calendar: NoCalendar(),
                                calls: NoCalls(), typer: KeyboardTyper(line: line) { Clipboard.copy($0) }, keys: NoShortcuts(),
                                access: PhoneAccess(hearsFile: hearsFile), signIn: NoSignIn(), meaning: MacMeaning())
        let phone = PhoneApp(app: AppModel(services: services, preferences: preferences), line: line, keepOn: { sounds.keepOn(until: $0) }, input: { sounds.input },
                             microphone: { sounds.microphoneName }, welcome: store)
        sounds.onMove = { [weak phone] _ in phone?.inputMoved() }
        return phone
    }
}
#endif
