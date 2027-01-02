import Foundation
import Observation
import PumaCore

/// The Mac's app, on the iPhone and the iPad: the same models, with the keyboard's line and the phone's own writer.
@MainActor @Observable public final class PhoneApp {
    /// The pages of the tabs.
    public enum Page: Hashable, Sendable { case notetaker, dictation }

    public let app: AppModel
    /// The tab on show.
    public var page = Page.notetaker
    /// The tab whose Settings are open over its page; nil: none.
    public private(set) var settingsOver: Page?
    /// What is searched for among the dictations; nil: no search field.
    public private(set) var dictationSearch: String?
    /// Until when the keyboard may start a dictation from any app, while the input is on; nil: Puma is not ready.
    public private(set) var readyUntil: ReadyEnd?
    @ObservationIgnored public let keyboard: KeyboardBridge
    /// The first start, until it is finished; nil where there is none, as in a test of the pages.
    public let welcome: WelcomeModel?
    /// The search of the notes, with the Mac's own search (ADR 0002). Notes only: the dictations have their own tab.
    @ObservationIgnored public let search: NoteSearch
    /// The note on the screen; nil: the notes.
    public private(set) var reading: UUID?
    /// The Puma keyboard has Full Access: without it, it cannot write to the shared folder, so its first ask shows it.
    public private(set) var keyboardHasFullAccess = false
    /// Where the notetaker's sheet stands; moved only in `move(_:)`.
    public private(set) var recording = Recording.none
    @ObservationIgnored private let keepOn: @MainActor (ReadyEnd) -> Void
    @ObservationIgnored private let readInput: @MainActor () -> PhoneInput
    @ObservationIgnored private var beating: Task<Void, Never>?
    /// Asks for the microphone, once the person made Puma ready; a test awaits it.
    @ObservationIgnored private(set) var asking: Task<Void, Never>?
    /// Tells the keyboard that the input moved; a test awaits it.
    @ObservationIgnored private(set) var telling: Task<Void, Never>?
    @ObservationIgnored private var keptOn = ReadyEnd.at(.distantPast)

    /// `keepOn`: keeps the microphone on until a time, so that the keyboard can start a dictation from the background;
    /// `input`: where the microphone's input stands now. The keyboard is told Puma is ready only while it is on.
    /// `microphone`: the name of the input Puma hears with, which the keyboard shows while it listens.
    /// `welcome`: where the first start keeps that it is finished; nil, no first start.
    public init(app: AppModel, line: any KeyboardLine, keepOn: @escaping @MainActor (ReadyEnd) -> Void = { _ in },
                input: @escaping @MainActor () -> PhoneInput = { .on }, microphone: @escaping @MainActor () -> String = { "" },
                welcome: UserDefaults? = nil) {
        Signposts.begin(.launchToPage)
        self.app = app
        self.keepOn = keepOn
        readInput = input
        let keyboard = KeyboardBridge(app: app, line: line, input: input, microphone: microphone)
        self.keyboard = keyboard
        self.welcome = welcome.map { WelcomeModel(store: $0, access: app.services.access) { keyboard.hasHeardTheKeyboardLately() } }
        search = NoteSearch { [notes = app.notes] in notes.saved.filter { $0.kind == .notetaker } }
        app.notetaker.onNews = { [weak self] in self?.heard($0) }
    }

    /// The link the mark on the keyboard's bar opens: Puma on its notes, asking for nothing.
    public static let notesLink = "puma://notes"

    /// Where the microphone's input stands: the keyboard's "getting ready" follows from `opening`.
    public var input: PhoneInput { readInput() }

    /// The phone's own model writes titles and summaries when it is there: a fresh phone has chosen none.
    public func start() {
        guard beating == nil else { return }
        if !app.preferences.hasChosenWriter, app.services.writing.isReady(.mac) { app.preferences.choose(.mac) }
        beat()
        beating = every(Link.beat) { [weak self] in self?.beat() }
    }

    /// Puma came to the front, by itself or from any link: it looks at the keyboard again, and makes nothing ready, so
    /// the microphone stays off.
    public func wake() {
        beat()
        welcome?.look()
    }

    /// The link the keyboard's mic opens, whole: no path, no query.
    public static let keyboardsLink = "puma://dictate"

    /// Puma was opened by a link: only the keyboard's own may ask for the microphone. The mark's opens it on its notes,
    /// closing a note that was open.
    public func opened(_ url: URL) async {
        if url.absoluteString == Self.notesLink { closeNote() }
        guard url.absoluteString == Self.keyboardsLink else { return wake() }
        await openedByKeyboard()
    }

    /// Opened by the keyboard's mic, pressed on purpose: Puma is made ready, as by the Dictation page's round button.
    public func openedByKeyboard() async {
        makeReady()
        await asking?.value
    }

    /// The Dictation page's round button, or the keyboard's own link: besides a recording, the only ways Puma asks for
    /// the microphone, and the only ways it is made ready. Once allowed, the input goes on for the time chosen in
    /// Settings, so the keyboard can start dictations from the background.
    public func makeReady() {
        let access = app.services.access
        // Refused before: the way to allow it is in Settings, so that opens; nothing is made ready without it.
        guard access.microphone != .denied else { return access.open(.microphone) }
        keyboard.makeReady()
        beat()
        guard access.microphone == .notAsked, asking == nil else { return }
        asking = Task { [weak self] in
            let isAllowed = await access.askForMicrophone()
            guard let self else { return }
            asking = nil
            guard isAllowed else { return }
            keptOn = .at(.distantPast)
            beat()
        }
    }

    /// The ready bar, pressed: Puma is no longer ready, and the microphone goes off.
    public func endReady() {
        keyboard.endReady()
        beat()
    }

    /// The dictations, a day at a time, the newest first: those with the words searched for, while a search is open.
    public var dictationDays: [NoteDay] {
        guard searchesWords, let words = dictationSearch?.trimmingCharacters(in: .whitespaces) else { return app.library.dictationDays }
        return NoteDay.group(app.notes.saved.filter { $0.kind == .dictation && $0.text.localizedStandardContains(words) })
    }

    /// Words are searched for: not only an open field, nor only spaces.
    public var searchesWords: Bool { !(dictationSearch?.trimmingCharacters(in: .whitespaces) ?? "").isEmpty }

    /// Opens or closes the search among the dictations; closed, it forgets what was searched for.
    public func searchDictations(_ isOpen: Bool) { dictationSearch = isOpen ? dictationSearch ?? "" : nil }

    /// What is typed in the search among the dictations.
    public func typeSearch(_ words: String) { dictationSearch = words }

    /// Opens or closes Settings over the page of a tab.
    public func showSettings(_ isShown: Bool, over page: Page) {
        if isShown { settingsOver = page } else if settingsOver == page { settingsOver = nil }
    }

    /// The round record button, or a meeting still to come, tapped: the note begins under its sheet, over the notes,
    /// named after `event` with its people when one is given.
    public func startNotetaker(for event: MeetingEvent? = nil) {
        reading = nil
        app.notetaker.begin(event)
    }

    public func stopNotetaker() { app.notetaker.stop() }

    /// What floats at the foot of the Notetaker: the record button, the black bar the sheet was pulled into, or nothing
    /// while the sheet is up, so the iPad never shows the bar under it.
    public enum Foot: Equatable {
        case start, bar(UUID), hidden

        /// What stands at the foot while the notetaker's sheet is at `recording`: no state of its own.
        init(_ recording: Recording) {
            switch recording {
            case .recording(let id, .bar): self = .bar(id)
            case .recording(_, .up): self = .hidden
            case .none, .writing, .mistaken: self = .start
            }
        }
    }

    public var foot: Foot { Foot(recording) }

    /// The sheet is pulled down into the black bar.
    public func pullDown() { move(.pull) }

    /// The black bar is tapped: the sheet comes back.
    public func openSheet() { move(.open) }

    /// Whether the recording sheet stands over the page; false pulls it down, as the system's swipe does.
    public var isSheetUp: Bool {
        get { if case .recording(_, .up) = recording { true } else { false } }
        set { if !newValue { pullDown() } }
    }

    /// Keep or Discard, under "Started by mistake?": the Mac's answer to the same question.
    public func keep(isYes: Bool) {
        guard case .mistaken(let id) = recording else { return }
        move(.answered)
        app.answer(.keep(id), isYes: isYes)
    }

    /// The line under a note's name: it is being recorded, or it is written and summed up.
    public func isRecording(_ id: UUID) -> Bool { if case .recording(id, _) = recording { true } else { false } }
    public func isWriting(_ id: UUID) -> Bool { recording == .writing(id) || app.after.work[id] != nil }

    /// What the notetaker says became of its note: a finished one opens, a short one asks on the notes.
    private func heard(_ news: NotetakerModel.News) {
        guard move(.news(news)) else { return }
        if case .done(let id) = news { reading = id }
    }

    /// The one place the recording moves. False: the move was refused.
    @discardableResult private func move(_ move: Recording.Move) -> Bool {
        guard let next = recording.after(move) else { return false }
        recording = next
        return true
    }

    /// Opens a note. While one is recorded its line, or any other, brings the sheet back; while the last of it is written,
    /// nothing opens until it is.
    public func read(_ note: Note) {
        switch recording {
        case .recording: return openSheet()
        case .writing: return
        case .none, .mistaken: break
        }
        app.open(note)
        reading = note.id
    }

    public func closeNote() { reading = nil }

    /// Move to Trash, from the note's menu: the note goes, and its page with it. The one being recorded stays.
    public func delete(_ id: UUID) {
        app.delete(id)
        if reading == id, app.notes.note(id) == nil { closeNote() }
    }

    /// A note is open: false closes it, as iOS's back button does.
    public var isReading: Bool {
        get { reading != nil }
        set { if !newValue { closeNote() } }
    }

    /// The notes, a day at a time, the newest first.
    /// The saved notes, a day at a time, the newest first. The note being recorded or written stands apart, in its own line
    /// (`drafting`), so the list does not change with every word of it.
    public var days: [NoteDay] {
        let draft = drafting
        return NoteDay.group(app.notes.saved.filter { $0.kind == .notetaker && $0.id != draft })
    }

    /// The note being recorded, or whose last words are being written.
    public var drafting: UUID? {
        switch recording {
        case .recording(let id, _), .writing(let id): id
        case .none, .mistaken: nil
        }
    }

    /// The microphone's input moved: the keyboard hears that Puma is ready, or no longer is, on the main actor's next turn,
    /// not at the next beat. Never inside the move: that may run inside the keyboard's own start, which would read the
    /// same ask again and start it twice.
    public func inputMoved() {
        telling?.cancel()
        telling = Task { [weak self] in
            self?.keyboard.beat()
            self?.lookReady()
        }
    }

    /// The input first: it opens off the main thread, and says when it is on through `inputMoved()`.
    private func beat() {
        if keyboard.readyUntil != keptOn {
            keptOn = keyboard.readyUntil
            keepOn(keptOn)
        }
        keyboard.beat()
        lookReady()
        if !keyboardHasFullAccess, keyboard.hasHeardTheKeyboard { keyboardHasFullAccess = true }
    }

    /// Ready while the ready time runs and the input is on, as the keyboard is told.
    private func lookReady(at now: Date = Date()) {
        let until = keyboard.readyUntil.isAfter(now) && input == .on ? keyboard.readyUntil : nil
        if until != readyUntil { readyUntil = until }
    }

    isolated deinit {
        beating?.cancel()
        telling?.cancel()
        asking?.cancel()
    }
}
