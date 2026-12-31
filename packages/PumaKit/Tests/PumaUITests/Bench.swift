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
    let writing: ScriptedWriting
    let signIn: ScriptedSignIn
    let voices: ScriptedVoices

    init(speech: ScriptedSpeech = ScriptedSpeech("Move the design review to Thursday at three and tell Anna."), voices: [VoiceStretch] = [], notes: [Note] = [],
         canType: Bool = true, microphone: Permission = .granted, calls: [AppSound] = [], writing: ScriptedWriting = ScriptedWriting(),
         voicesWait: Gate? = nil, signIn: ScriptedSignIn = ScriptedSignIn(logins: [.claude: .signedIn(Account(plan: "Claude Pro", isOwnLogin: true))]),
         meaning: ScriptedMeaning = ScriptedMeaning()) async {
        store = MemoryNotes(notes)
        typer = PaperTyper(canType: canType)
        access = OpenAccess(microphone: microphone)
        self.writing = writing
        self.signIn = signIn
        self.voices = ScriptedVoices(voices, gate: voicesWait)
        let suite = "tech.warike.puma.tests.\(UUID().uuidString)", defaults = UserDefaults(suiteName: suite) ?? .standard
        defaults.removePersistentDomain(forName: suite)
        let services = Services(speech: speech, sounds: sounds, sorter: self.voices, writing: writing, store: store, calendar: calendar,
                                calls: ScriptedCalls(calls), typer: typer, keys: keys, access: access, signIn: signIn, meaning: meaning)
        app = AppModel(services: services, preferences: Preferences(store: defaults, name: "Sam Rivera"))
        app.start()
        await app.recorder.load()
    }

    /// Lets the work that was started run, until `isDone`. False: it never was, in 30 s, a limit only to fail by.
    func settle(until isDone: () -> Bool) async -> Bool {
        for _ in 0..<6_000 where !isDone() { try? await Task.sleep(for: .milliseconds(5)) }
        return isDone()
    }

    func meet() async -> Note? {
        app.notetaker.begin()
        app.notetaker.stop()
        _ = await settle { app.meeting.phase == .done && app.meeting.step == nil }
        return store.all().first
    }
}
