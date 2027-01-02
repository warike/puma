import Foundation
import Observation
import PumaCore

/// The Mac's app, on the iPhone and the iPad: the same models, with the keyboard's line and the phone's own writer.
@MainActor @Observable public final class PhoneApp {
    public let app: AppModel
    @ObservationIgnored public let keyboard: KeyboardBridge
    /// The search of the notes, with the Mac's own search (ADR 0002). Notes only: the dictations have their own tab.
    @ObservationIgnored public let search: NoteSearch
    /// The note on the screen; nil: the notes.
    public private(set) var reading: UUID?
    /// The Puma keyboard has Full Access: without it, it cannot write to the shared folder, so its first ask shows it.
    public private(set) var keyboardHasFullAccess = false
    /// Where the notetaker's sheet stands; moved only in `move(_:)`.
    public private(set) var recording = Recording.none
    @ObservationIgnored private let keepOn: @MainActor (Date) -> Void
    @ObservationIgnored private let readInput: @MainActor () -> PhoneInput
    @ObservationIgnored private var beating: Task<Void, Never>?
    /// Tells the keyboard that the input moved; a test awaits it.
    @ObservationIgnored private(set) var telling: Task<Void, Never>?
    @ObservationIgnored private var keptOn = Date.distantPast

    /// `keepOn`: keeps the microphone on until a time, so that the keyboard can start a dictation from the background;
    /// `input`: where the microphone's input stands now. The keyboard is told Puma is ready only while it is on.
    public init(app: AppModel, line: any KeyboardLine, keepOn: @escaping @MainActor (Date) -> Void = { _ in },
                input: @escaping @MainActor () -> PhoneInput = { .on }) {
        Signposts.begin(.launchToPage)
        self.app = app
        self.keepOn = keepOn
        readInput = input
        keyboard = KeyboardBridge(app: app, line: line) { input() == .on }
        search = NoteSearch { [notes = app.notes] in notes.saved.filter { $0.kind == .notetaker } }
        app.notetaker.onNews = { [weak self] in self?.heard($0) }
    }

    /// Where the microphone's input stands: the keyboard's "getting ready" follows from `opening`.
    public var input: PhoneInput { readInput() }

    /// The phone's own model writes titles and summaries when it is there: a fresh phone has chosen none.
    public func start() {
        guard beating == nil else { return }
        if !app.preferences.hasChosenWriter, app.services.writing.isReady(.mac) { app.preferences.choose(.mac) }
        wake()
        beating = every(Link.beat) { [weak self] in self?.beat() }
    }

    /// Puma came to the front, by itself or from the keyboard.
    public func wake() {
        keyboard.wake()
        beat()
    }

    /// The link the keyboard's mic opens, whole: no path, no query.
    public static let keyboardsLink = "puma://dictate"

    /// Puma was opened by a link: only the keyboard's own may ask for the microphone.
    public func opened(_ url: URL) async {
        guard url.absoluteString == Self.keyboardsLink else { return wake() }
        await openedByKeyboard()
    }

    /// Opened by the keyboard's mic, pressed on purpose: the one time, besides a recording, that Puma asks for the
    /// microphone. Once allowed, it goes on, so the keyboard can start dictations from the background.
    public func openedByKeyboard() async {
        wake()
        let access = app.services.access
        guard access.microphone == .notAsked, await access.askForMicrophone() else { return }
        keptOn = .distantPast
        beat()
    }

    /// The round record button: the note begins under its sheet, over the notes.
    public func startNotetaker() {
        reading = nil
        app.notetaker.begin()
    }

    public func stopNotetaker() { app.notetaker.stop() }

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
        telling = Task { [weak self] in self?.keyboard.beat() }
    }

    /// The input first: it opens off the main thread, and says when it is on through `inputMoved()`.
    private func beat() {
        if keyboard.readyUntil != keptOn {
            keptOn = keyboard.readyUntil
            keepOn(keptOn)
        }
        keyboard.beat()
        if !keyboardHasFullAccess, keyboard.hasHeardTheKeyboard { keyboardHasFullAccess = true }
    }

    isolated deinit {
        beating?.cancel()
        telling?.cancel()
    }
}
