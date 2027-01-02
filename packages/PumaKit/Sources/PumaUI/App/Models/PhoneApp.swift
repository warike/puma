import Foundation
import Observation
import PumaCore

/// The Mac's app, on the iPhone and the iPad: the same models, with the keyboard's line and the phone's own writer.
@MainActor @Observable public final class PhoneApp {
    public let app: AppModel
    @ObservationIgnored public let keyboard: KeyboardBridge
    /// The note on the screen; nil: the notes.
    public private(set) var reading: UUID?
    /// The Puma keyboard has Full Access: without it, it cannot write to the shared folder, so its first ask shows it.
    public private(set) var keyboardHasFullAccess = false
    @ObservationIgnored private let keepOn: @MainActor (Date) -> Void
    @ObservationIgnored private let readInput: @MainActor () -> PhoneInput
    @ObservationIgnored private var beating: Task<Void, Never>?
    /// Tells the keyboard that the input moved; a test awaits it.
    @ObservationIgnored private(set) var telling: Task<Void, Never>?
    @ObservationIgnored private var keptOn = Date.distantPast

    /// `keepOn`: keeps the microphone on until a time, so that the keyboard can start a dictation from the background;
    /// `input`: where the microphone's input stands now. The keyboard is told Puma is ready only while it is on.
    /// `microphone`: the name of the input Puma hears with, which the keyboard shows while it listens.
    public init(app: AppModel, line: any KeyboardLine, keepOn: @escaping @MainActor (Date) -> Void = { _ in },
                input: @escaping @MainActor () -> PhoneInput = { .on }, microphone: @escaping @MainActor () -> String = { "" }) {
        Signposts.begin(.launchToPage)
        self.app = app
        self.keepOn = keepOn
        readInput = input
        keyboard = KeyboardBridge(app: app, line: line, input: input, microphone: microphone)
    }

    /// The link the mark on the keyboard's bar opens: Puma on its notes, asking for nothing.
    public static let notesLink = "puma://notes"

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

    /// Puma was opened by a link: only the keyboard's own may ask for the microphone. The mark's opens it on its notes,
    /// closing a note that was open.
    public func opened(_ url: URL) async {
        if url.absoluteString == Self.notesLink { closeNote() }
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

    public func startNotetaker() {
        app.notetaker.begin()
        reading = app.meeting.id
    }

    public func read(_ note: Note) {
        app.open(note)
        reading = note.id
    }

    public func closeNote() { reading = nil }

    /// A note is open: false closes it, as iOS's back button does.
    public var isReading: Bool {
        get { reading != nil }
        set { if !newValue { closeNote() } }
    }

    /// The notes, a day at a time, the newest first.
    public var days: [NoteDay] { NoteDay.group(app.notes.saved) }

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
