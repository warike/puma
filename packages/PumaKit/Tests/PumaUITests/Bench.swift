import CoreText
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

    init(speech: any SpeechService = ScriptedSpeech(Bench.said), voices: [VoiceStretch] = [], notes: [Note] = [],
         canType: Bool = true, microphone: Permission = .granted, calls: [AppSound] = [], writing: ScriptedWriting = ScriptedWriting(),
         voicesWait: Gate? = nil, signIn: ScriptedSignIn = ScriptedSignIn(logins: [.claude: .signedIn(Account(plan: "Claude Pro", isOwnLogin: true))]),
         meaning: ScriptedMeaning = ScriptedMeaning()) async {
        _ = Self.typefaces
        store = MemoryNotes(notes)
        typer = PaperTyper(canType: canType)
        access = OpenAccess(microphone: microphone, canPaste: canType)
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

    /// What the default speech hears: enough words for a summary.
    static let said = "Move the design review to Thursday at three, tell Anna the pricing page is ready, and send the notes out by Friday."

    static let headphones = MicrophoneChoice(id: "phones", name: "Studio headphones", link: .bluetooth)
    /// A name longer than a dropdown is wide.
    static let longMicrophone = MicrophoneChoice(id: "array", name: "Conference room array microphone with echo cancelling")
    static let microphoneCard = IslandModel.Card.microphone(NewMicrophone(headphones, before: "desk"))

    /// The app's own typefaces, which the app finds in its bundle. Without them each text asks a weight of a font that is
    /// not there, and macOS says so in a dozen lines, a million lines in a run of the tests.
    private static let typefaces: Void = {
        let folder = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appending(path: "../../../../apps/macos/Resources/fonts").standardized
        let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
        for file in files where file.pathExtension == "ttf" { CTFontManagerRegisterFontsForURL(file as CFURL, .process, nil) }
    }()

    /// Lets the work that was started run, until `isDone`; see `PumaMocks.settle`.
    func settle(within bound: Duration = .seconds(30), until isDone: () -> Bool) async -> Bool { await PumaMocks.settle(within: bound, until: isDone) }

    func meet() async -> Note? {
        app.notetaker.begin()
        app.notetaker.stop()
        _ = await settle { app.meeting.phase == .done && app.meeting.step == nil }
        return store.all().first
    }
}
