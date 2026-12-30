import Foundation
import PumaCore
import PumaMocks
@testable import PumaUI

/// The app on in-memory services, for one test.
@MainActor struct Bench {
    let app: AppModel
    let sounds = HandSounds()
    let store: MemoryNotes
    let calendar = ScriptedCalendar()
    let typer: PaperTyper
    let keys = HandKeys()
    let access: OpenAccess

    init(speech: ScriptedSpeech = ScriptedSpeech("Move the design review to Thursday at three and tell Anna."), voices: [VoiceStretch] = [], notes: [Note] = [],
         canType: Bool = true, microphone: Permission = .granted, calls: [AppSound] = []) async {
        store = MemoryNotes(notes)
        typer = PaperTyper(canType: canType)
        access = OpenAccess(microphone: microphone)
        let suite = "tech.warike.puma.tests.\(UUID().uuidString)", defaults = UserDefaults(suiteName: suite) ?? .standard
        defaults.removePersistentDomain(forName: suite)
        let services = Services(speech: speech, sounds: sounds, sorter: ScriptedVoices(voices), writing: ScriptedWriting(), store: store, calendar: calendar,
                                calls: ScriptedCalls(calls), typer: typer, keys: keys, access: access)
        app = AppModel(services: services, preferences: Preferences(store: defaults, name: "Sam Rivera"))
        app.start()
        await app.recorder.load()
    }

    /// Lets the work that was started run, until `isDone`. False: it never was.
    func settle(seconds: Double = 2, until isDone: () -> Bool) async -> Bool {
        for _ in 0..<Int(seconds * 200) where !isDone() { try? await Task.sleep(for: .milliseconds(5)) }
        return isDone()
    }

    func meet() async -> Note? {
        app.notetaker.begin()
        app.notetaker.stop()
        _ = await settle { app.meeting.phase == .done && app.meeting.step == nil }
        return store.all().first
    }
}
