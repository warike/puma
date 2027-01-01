#if os(macOS)
import AppKit
import PumaAdapters
import PumaCore
import PumaMocks
import PumaStartup
import PumaUI

/// Measures the real app, unseen, once: how fast it starts, what it costs at rest, and how fast and how well it hears.
/// Files stand in for the microphone and a stopwatch for the cursor; the call sensor is the real one, as in the app.
@MainActor final class Benchmark {
    /// A sound file, read only when its sound is needed: a long call stays out of the memory that is measured.
    struct Clip {
        let name: String
        let url: URL
        let seconds: Double
        var sound: [Float] { PumaCheck.sound(url.path) }
    }

    let clock = ContinuousClock()
    let sounds: FileSounds
    let keys = HandKeys()
    let typer = Stopwatch()
    let sorter = VoiceSorting(models: Startup.models.appendingPathComponent("speakers"))
    let app: AppModel
    let idleSeconds: Double
    let dictations: [Clip], two: Clip, long: Clip
    private let shell: AppShell
    let out: URL
    private let made = Date()

    /// `clips`: said one after the other, each as a dictation. `two`: two voices, to be told apart. `long`: a call,
    /// played `speed` times as fast as real sound.
    init(out: String, idleSeconds: Double, long: String, two: String, clips: [String], speed: Double = 1) {
        func clip(_ path: String) -> Clip {
            let url = URL(fileURLWithPath: path)
            guard let sound = try? FileSound(url) else { fail("cannot read \(path)") }
            return Clip(name: url.deletingPathExtension().lastPathComponent, url: url, seconds: Double(sound.count) / Double(Sound.rate))
        }
        self.out = URL(fileURLWithPath: out)
        self.idleSeconds = idleSeconds
        dictations = clips.map(clip)
        self.two = clip(two)
        self.long = clip(long)
        sounds = FileSounds(room: self.long.url, speed: speed)
        let suite = "tech.warike.puma.check.bench", notes = FileManager.default.temporaryDirectory.appendingPathComponent("puma-bench-\(UUID().uuidString)")
        UserDefaults.standard.removePersistentDomain(forName: suite)
        let preferences = Preferences(store: UserDefaults(suiteName: suite) ?? .standard, name: "Sam Rivera")
        app = AppModel(services: Services(speech: SpeechEngine(models: Startup.models), sounds: sounds, sorter: sorter, writing: ScriptedWriting(), store: NoteFolder(notes),
                                          calendar: ScriptedCalendar(), calls: AppSounds(), typer: typer, keys: keys, access: OpenAccess(), signIn: ScriptedSignIn(), meaning: ScriptedMeaning()),
                       preferences: preferences)
        shell = AppShell(app: app, isUnseen: true)
    }

    func run() async throws {
        app.start()
        await app.recorder.load()
        guard app.recorder.isReady else { fail("the models did not load") }
        let ready = Date()
        let launch = Launch(toReady: Usage.processStart().map { ready.timeIntervalSince($0) } ?? -1, madeToReady: ready.timeIntervalSince(made))
        print(String(format: "ready after %.2f s", launch.toReady))
        let idle = await rest("idle")
        var dictated: [Dictated] = []
        for clip in dictations { dictated.append(await dictate(clip)) }
        let sorted = try await sort(two)
        let call = await take(long)
        app.windows.hide(.meeting)
        let after = await rest("idle after work")
        let result = BenchRun(launch: launch, idle: idle, idleAfterWork: after, dictations: dictated, sorting: sorted, call: call,
                              footprintPeakMB: Usage.now().peakFootprint)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(result).write(to: out)
        print("wrote \(out.path)")
    }

    /// Nothing shown, nothing recorded: what the app costs while it waits. After a moment to settle.
    private func rest(_ name: String) async -> Spent {
        await pause(5)
        print("\(name): \(Int(idleSeconds)) s from now, pid \(getpid())")
        let start = Usage.now(), began = clock.now
        await pause(idleSeconds)
        let spent = Spent(from: start, to: Usage.now(), over: (clock.now - began).seconds)
        print(String(format: "  %.2f %% of a core, %.1f wakeups/s, %.0f MB", spent.cpuPercent, spent.wakeupsPerSecond, spent.footprintMB))
        return spent
    }

    func pause(_ seconds: Double) async { try? await Task.sleep(for: .seconds(seconds)) }

    /// Waits for `isDone`, looking every few milliseconds; nil when it never was. `meanwhile` runs at every look.
    func wait(_ seconds: Double, every step: Double = 0.005, meanwhile: () -> Void = {}, until isDone: () -> Bool) async -> ContinuousClock.Instant? {
        let end = clock.now + .seconds(seconds)
        while !isDone(), clock.now < end {
            meanwhile()
            await pause(step)
        }
        return isDone() ? clock.now : nil
    }
}

/// Stands in for the cursor: keeps what would be typed, and when.
@MainActor final class Stopwatch: TextTyper {
    private(set) var typed: [(text: String, at: ContinuousClock.Instant)] = []

    func type(_ text: String) -> Bool {
        typed.append((text, ContinuousClock.now))
        return true
    }

    func copy(_ text: String) {}
}

extension Duration {
    var seconds: Double { Double(components.seconds) + Double(components.attoseconds) / 1e18 }
}

struct Launch: Codable {
    /// From the moment macOS started the process to the models being loaded.
    let toReady: Double
    /// From the app being made to the models being loaded.
    let madeToReady: Double
}

struct BenchRun: Codable {
    let launch: Launch
    let idle: Spent
    let idleAfterWork: Spent
    let dictations: [Dictated]
    let sorting: Sorted
    let call: Called
    let footprintPeakMB: Double
}
#endif
