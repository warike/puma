import Foundation
import Observation
import PumaCore

/// The Mac's app, on the iPhone and the iPad: the same models, with the keyboard's line and the phone's own writer.
@MainActor @Observable public final class PhoneApp {
    public let app: AppModel
    @ObservationIgnored public let keyboard: KeyboardBridge
    /// The note on the screen; nil: the notes.
    public private(set) var reading: UUID?
    @ObservationIgnored private let keepOn: @MainActor (Date) -> Void
    @ObservationIgnored private var beating: Task<Void, Never>?
    @ObservationIgnored private var keptOn = Date.distantPast

    /// `keepOn`: keeps the microphone on until a time, so that the keyboard can start a dictation from the background.
    public init(app: AppModel, line: any KeyboardLine, keepOn: @escaping @MainActor (Date) -> Void = { _ in }) {
        self.app = app
        self.keepOn = keepOn
        keyboard = KeyboardBridge(app: app, line: line)
    }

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

    public func startNotetaker() {
        app.notetaker.begin()
        reading = app.meeting.id
    }

    public func read(_ note: Note) {
        app.open(note)
        reading = note.id
    }

    public func closeNote() { reading = nil }

    /// The notes, a day at a time, the newest first.
    public var days: [NoteDay] { NoteDay.group(app.notes.saved) }

    private func beat() {
        keyboard.beat()
        guard keyboard.readyUntil != keptOn else { return }
        keptOn = keyboard.readyUntil
        keepOn(keptOn)
    }

    isolated deinit { beating?.cancel() }
}
