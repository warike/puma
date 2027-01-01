#if os(macOS)
import Foundation
import PumaAdapters
import PumaCore
import PumaUI

/// Builds the app on the real Mac: the one place that knows every module.
@MainActor public enum Startup {
    public static func app() -> AppModel {
        let store = UserDefaults.standard, access = SystemAccess(store: store), models = models
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let services = Services(speech: SpeechEngine(models: models), sounds: MacSound(), sorter: VoiceSorting(models: models.appendingPathComponent("speakers")),
                                writing: MacWriting(), store: NoteFolder(support.appendingPathComponent("Puma/notes")), calendar: MacCalendars(access: access),
                                calls: AppSounds(), typer: CursorTyper(), keys: MacShortcuts(), access: access, signIn: CLISignIn(), meaning: MacMeaning())
        return AppModel(services: services, preferences: Preferences(store: store))
    }

    /// The model files in the app.
    public nonisolated static var models: URL { Bundle.main.bundleURL.appendingPathComponent("Contents/Resources/models") }
}
#endif
