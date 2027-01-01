#if os(macOS)
import AppKit
import PumaAdapters
import PumaCore
import PumaMocks
import PumaStartup
import PumaUI

/// The real app, unseen and at rest: what it costs while nobody uses it. The call sensor is the real one, as in the
/// app; nothing listens to the microphone, nothing asks for a permission.
@MainActor enum Idle {
    /// `loaded`: with the speech models in memory, as after launch.
    static func run(seconds: Double, loaded: Bool) async {
        let suite = "tech.warike.puma.check.idle", notes = FileManager.default.temporaryDirectory.appendingPathComponent("puma-idle-\(UUID().uuidString)")
        UserDefaults.standard.removePersistentDomain(forName: suite)
        let services = Services(speech: SpeechEngine(models: Startup.models), sounds: FileSounds(room: URL(fileURLWithPath: "/dev/null")),
                                sorter: ScriptedVoices(), writing: ScriptedWriting(), store: NoteFolder(notes), calendar: ScriptedCalendar(),
                                calls: AppSounds(), typer: PaperTyper(), keys: HandKeys(), access: OpenAccess(), signIn: ScriptedSignIn(), meaning: ScriptedMeaning())
        let app = AppModel(services: services, preferences: Preferences(store: UserDefaults(suiteName: suite) ?? .standard, name: "Sam Rivera"))
        let shell = AppShell(app: app, isUnseen: true)
        app.start()
        let clock = ContinuousClock()
        if loaded {
            let took = await clock.measure { await app.recorder.load() }
            print("loaded in \(took)")
        }
        try? await Task.sleep(for: .seconds(5))
        let start = Usage.now(), began = clock.now
        try? await Task.sleep(for: .seconds(seconds))
        let spent = Spent(from: start, to: Usage.now(), over: Double((clock.now - began) / .milliseconds(1)) / 1_000)
        print(String(format: "idle %.0f s: %.3f s cpu, %.2f %% of a core, %.1f wakeups/s, %.1f MB", spent.seconds, spent.cpuSeconds, spent.cpuPercent,
                     spent.wakeupsPerSecond, spent.footprintMB))
        withExtendedLifetime(shell) {}
    }
}
#endif
