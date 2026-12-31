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

    /// Opened from a terminal, as the check tool is, the app starts again with what its `Info.plist` asks of the
    /// environment, as when it is opened from the Finder: no cache of freed large blocks (`MallocLargeCache`), which the
    /// allocator keeps dirty and gives none of back, in a long call up to 300 MB more than the app used.
    public nonisolated static func startAsOpened() {
        let asked = Bundle.main.object(forInfoDictionaryKey: "LSEnvironment") as? [String: String] ?? [:]
        let missing = asked.filter { ProcessInfo.processInfo.environment[$0.key] != $0.value }
        guard !missing.isEmpty, let path = Bundle.main.executablePath else { return }
        for (name, value) in missing { setenv(name, value, 1) }
        execv(path, CommandLine.unsafeArgv)
    }

    /// The model files in the app.
    public nonisolated static var models: URL { Bundle.main.bundleURL.appendingPathComponent("Contents/Resources/models") }
}
