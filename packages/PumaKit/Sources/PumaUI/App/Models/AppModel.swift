import Foundation
import Observation
import PumaCore

/// Everything the app needs from the Mac.
@MainActor public struct Services {
    let speech: any SpeechService
    let sounds: any SoundSources
    let sorter: any VoiceSorter
    let writing: any WritingService
    let store: any NoteStore
    let calendar: any CalendarSource
    let calls: any CallSensor
    let typer: any TextTyper
    let keys: any ShortcutKeys
    let access: any MacAccess
    let signIn: any SignInTool
    let meaning: any MeaningService

    public init(speech: any SpeechService, sounds: any SoundSources, sorter: any VoiceSorter, writing: any WritingService, store: any NoteStore,
                calendar: any CalendarSource, calls: any CallSensor, typer: any TextTyper, keys: any ShortcutKeys, access: any MacAccess,
                signIn: any SignInTool, meaning: any MeaningService) {
        self.speech = speech
        self.sounds = sounds
        self.sorter = sorter
        self.writing = writing
        self.store = store
        self.calendar = calendar
        self.calls = calls
        self.typer = typer
        self.keys = keys
        self.access = access
        self.signIn = signIn
        self.meaning = meaning
    }
}

/// Holds the models, and does what takes more than one of them.
@MainActor @Observable public final class AppModel {
    public let preferences: Preferences
    public let notes: NotesModel
    public let recorder: Recorder
    public let island: IslandModel
    public let windows: WindowsModel
    public let agenda: AgendaModel
    public let meeting: MeetingModel
    public let library: LibraryModel
    public let after: AfterCallModel
    public let dictation: DictationModel
    public let notetaker: NotetakerModel
    public let meetingTalk: TalkModel
    public let libraryTalk: TalkModel
    public let connections: ConnectionsModel
    public let keyboard: ShortcutsModel
    public let toasts: Toasts
    let services: Services
    /// Puma may paste where the cursor is. Otherwise the words stay on the clipboard, and Settings says how to turn it on.
    public private(set) var canPaste: Bool

    @ObservationIgnored private var detector = CallDetector()
    @ObservationIgnored private var newcomers = MicrophoneDetector()
    /// The microphone macOS used when last told.
    @ObservationIgnored private var usedMicrophone: String?
    @ObservationIgnored private var watching: [Task<Void, Never>] = []
    /// The apps that used sound when last told.
    @ObservationIgnored private var sounding: [AppSound] = []
    /// Armed only while a rule of the detector waits.
    @ObservationIgnored private var waking: Task<Void, Never>?

    public init(services: Services, preferences: Preferences) {
        self.services = services
        canPaste = services.access.canPaste
        self.preferences = preferences
        let notes = NotesModel(store: services.store), toasts = Toasts(), windows = WindowsModel(), agenda = AgendaModel(source: services.calendar)
        let recorder = Recorder(speech: services.speech, sorter: services.sorter, sounds: services.sounds, access: services.access, preferences: preferences, toasts: toasts)
        let keyboard = ShortcutsModel(preferences: preferences, keys: services.keys, toasts: toasts)
        let after = AfterCallModel(notes: notes, preferences: preferences, sorter: services.sorter, service: services.writing)
        let meeting = MeetingModel(notes: notes, preferences: preferences, recorder: recorder, after: after)
        let island = IslandModel(recorder: recorder, meeting: meeting, toasts: toasts, windows: windows, preferences: preferences, keyboard: keyboard)
        self.notes = notes
        self.keyboard = keyboard
        self.toasts = toasts
        self.windows = windows
        self.agenda = agenda
        self.recorder = recorder
        self.island = island
        self.after = after
        self.meeting = meeting
        library = LibraryModel(notes: notes)
        dictation = DictationModel(recorder: recorder, notes: notes, island: island, toasts: toasts, access: services.access, preferences: preferences,
                                   typer: services.typer, keys: services.keys)
        notetaker = NotetakerModel(recorder: recorder, notes: notes, meeting: meeting, after: after, agenda: agenda, island: island, windows: windows,
                                   toasts: toasts, access: services.access, preferences: preferences, calls: services.calls)
        meetingTalk = TalkModel(service: services.writing, preferences: preferences, readable: { meeting.hasSomethingToRead }) { _ in meeting.material }
        let everything = MeetingsMaterial(notes: notes, meaning: services.meaning)
        libraryTalk = TalkModel(service: services.writing, preferences: preferences, readable: { everything.hasSomethingToRead }) { await everything($0) }
        connections = ConnectionsModel(tool: services.signIn, preferences: preferences, access: services.access)
        connections.onConnect = { [weak self] in self?.connected($0) }
        connections.onDisconnect = { [weak self] in if self?.preferences.writer == $0.writer { self?.choose(nil) } }
        keyboard.beforeListening = { [dictation] in dictation.finish() }
        agenda.onSoon = { [weak self] in self?.offer($0) }
        agenda.onAnswer = { [weak windows] in windows?.showLast() }
    }

    // MARK: Starting and quitting

    /// Asks for what the app needs, and begins to listen for keys, calls and meetings.
    public func start() {
        bindKeys()
        services.access.askEarly { [weak self] in
            self?.bindKeys()
            self?.lookAgain()
        }
        agenda.start()
        connections.refresh()
        watching = [Task { [weak self, calls = services.calls] in
            for await apps in calls.changes() {
                self?.sounding = apps
                self?.lookForCall()
            }
        }, Task { [weak self, sounds = services.sounds] in
            for await microphones in sounds.changes() { self?.look(at: microphones) }
        }]
    }

    public var isRecording: Bool { recorder.mode != .idle }

    /// Writes down what was said before the app goes.
    public func finishRecording() async {
        await dictation.finishNow()
        await notetaker.finishNow()
    }

    private func bindKeys() {
        keyboard.bind(ShortcutActions(down: { [weak self] in self?.pressed($0) }, up: { [dictation] in if $0 == .pushToTalk { dictation.keyUp() } },
                                      chord: { [dictation] in dictation.keyChord() }, changed: { [keyboard] in keyboard.rebind() }))
    }

    /// What each key does when it goes down.
    func pressed(_ action: ShortcutAction) {
        switch action {
        case .pushToTalk: dictation.keyDown()
        case .handsFree: if recorder.mode == .dictating { dictation.finish() } else if recorder.mode == .idle { dictation.begin() }
        case .notetaker: notetaker.toggle()
        case .cancel: dictation.cancel()
        case .pasteLast: dictation.pasteLast()
        case .copyLast: dictation.copyLast()
        }
    }

    public var shortcuts: ShortcutNames { keyboard.names }
    /// The side of the pill. Another dictation app has its own on the left.
    public var side: Preferences.Side { preferences.side ?? (shortcuts.isShared ? .right : .left) }
    /// The version of the app that runs.
    public var version: String { Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "" }

    // MARK: Microphones

    public var microphones: [MicrophoneChoice] { services.sounds.microphones }

    private func look(at microphones: Microphones) {
        usedMicrophone = microphones.used
        if case .microphone(let asked) = island.card, !microphones.all.contains(asked.choice) { island.closeCard() }
        guard let new = newcomers.look(at: microphones, at: .now), new.choice.id != preferences.microphone, recorder.mode == .idle, island.card == nil
        else { return }
        island.show(.microphone(new))
    }

    /// It listens to the one macOS uses: nothing is chosen, or what is chosen is not connected.
    private var followsMacOS: Bool { !microphones.contains { $0.id == preferences.microphone } }

    /// No keeps the one used until now, also where macOS went over to the new one by itself.
    public func answer(_ new: NewMicrophone, isYes: Bool) {
        island.closeCard()
        if isYes { preferences.microphone = new.choice.id }
        else if followsMacOS, usedMicrophone == new.choice.id { preferences.microphone = new.before }
    }

    // MARK: Calls

    private func lookForCall() {
        let now = ContinuousClock.now, news = detector.look(at: sounding, at: now)
        waking?.cancel()
        waking = detector.wake.map { later($0 - now) { [weak self] in self?.lookForCall() } }
        switch news {
        case .started: callStarted()
        case .ended: notetaker.callEnded()
        case nil: break
        }
    }

    func callStarted() { offer(.init(title: agenda.current?.title ?? "Meeting detected", when: "Now")) }

    private func offer(_ event: MeetingEvent) {
        let minutes = max(1, Int((event.start.timeIntervalSinceNow / 60).rounded()))
        offer(.init(title: event.title, when: "In \(minutes) min", link: event.link))
    }

    private func offer(_ call: IslandModel.CallOffer) {
        guard recorder.mode == .idle, preferences.noticesCalls else { return }
        if case .question = island.card { return }
        island.show(.call(call))
    }

    public func accept(_ call: IslandModel.CallOffer) {
        island.closeCard()
        if let link = call.link { services.access.open(link) }
        notetaker.begin()
    }

    /// The answer to a question on the island.
    public func answer(_ question: IslandModel.Question, isYes: Bool) {
        island.closeCard()
        switch (question, isYes) {
        case (.keep, true): windows.show(.meeting)
        case (.keep(let id), false):
            notes.delete(id)
            windows.hide(.meeting)
        case (.add(let code), true): if !preferences.languages.contains(code) { preferences.toggle(language: code) }
        case (.add, false): break
        }
    }

    // MARK: Notes

    public func open(_ note: Note, summarize: Bool = false) {
        // While one is recorded, the window opens on it: the pill says it records.
        if notes.draft != nil { return windows.show(.meeting, focus: true) }
        if note.id != meeting.id { meetingTalk.close() }
        meeting.show(note.id, tab: summarize || note.summary != nil ? .summary : .transcript)
        windows.show(.meeting, focus: true)
        if summarize, preferences.writer != nil { after.summarize(note.id) }
    }

    /// The meeting being recorded, or the last one; without one, the list of them.
    public func openMeeting() { windows.show(meeting.id == nil ? .library : .meeting, focus: true) }

    public func startOrShowNotetaker() { if recorder.mode == .noting { openMeeting() } else { notetaker.begin() } }

    public func delete(_ id: UUID) {
        // Move to Trash is greyed out for the note being recorded.
        guard notes.draft?.id != id else { return }
        notetaker.forget(id)
        notes.delete(id)
        if meeting.id == id { windows.hide(.meeting) }
    }

    /// The person clicked Puma in the Dock.
    public func comeToFront() { if windows.front == nil { openLibrary() } else { windows.showLast() } }

    public func openLibrary(page: LibraryModel.Page? = nil, settings: LibraryModel.Settings? = nil) {
        if let page { library.page = page }
        library.settings = settings
        windows.show(.library, focus: true)
    }

    // MARK: Who writes

    /// It can write now: This Mac has Apple Intelligence on, or the person connected the provider.
    public func isReady(_ writer: Writer) -> Bool {
        guard let provider = writer.provider else { return services.writing.isReady(writer) }
        return connections.isConnected(provider)
    }

    /// A provider that is not connected, or whose command line signed out, is connected first, on its page in Settings; then
    /// it is the writer.
    public func choose(_ writer: Writer?) {
        if let provider = writer?.provider, !connections.isConnected(provider) {
            openLibrary(settings: .summaries)
            return connections.connect(provider)
        }
        // A sign-in left running would make its provider the writer again when it ends.
        for provider in Provider.allCases where provider.writer != writer { connections.cancel(provider) }
        preferences.choose(writer)
        if writer == .mac, !isReady(.mac) { services.access.open(.appleIntelligence) }
        meetingTalk.writerChosen()
        libraryTalk.writerChosen()
        guard meeting.phase == .done, let id = meeting.id else { return }
        if writer == nil { if meeting.tab == .summary { meeting.tab = .transcript } }
        else if meeting.step == nil, meeting.note.summary == nil, windows.isShown(.meeting) { after.summarize(id) }
    }

    private func connected(_ provider: Provider) {
        windows.showLast()
        choose(provider.writer)
    }

    public func openAccounts() { services.access.open(.accounts) }
    public func allowPasting() { services.access.open(.accessibility) }

    /// Reads again what the person allows, when they come back from System Settings.
    public func lookAgain() {
        canPaste = services.access.canPaste
        if canPaste { toasts.dismiss(titled: Toast.cantPasteTitle) }
    }
    public func open(_ link: URL) { services.access.open(link) }
}
