import Foundation
import Observation
import PumaCore

/// The app's own window: where it stands, and which notes it lists.
@MainActor @Observable public final class LibraryModel {
    public enum Page: Sendable { case home, notetaker, insights }
    public enum Settings: String, CaseIterable, Identifiable, Sendable {
        case general, notetaker, summaries, privacy
        public var id: Self { self }
    }

    public var page = Page.notetaker
    /// The page of Settings that is open; nil: closed.
    public var settings: Settings?
    /// What is searched for; nil: not searching.
    public var search: String?
    /// The meeting under the pointer.
    public var pointed: UUID?
    private let notes: NotesModel

    init(notes: NotesModel) { self.notes = notes }

    public var meetings: [Note] { notes.saved.filter { $0.kind == .notetaker && $0.contains(search ?? "") } }
    public var meetingDays: [NoteDay] { NoteDay.group(meetings) }
    public var dictationDays: [NoteDay] { NoteDay.group(notes.saved.filter { $0.kind == .dictation }) }
    /// The meeting under the pointer, or the newest.
    public var preview: Note? { meetings.first { $0.id == pointed } ?? meetings.first }
    public var folder: URL { notes.folder }

    /// What the notes add up to: Home's numbers and the Insights page.
    public var insights: Insights { Insights(notes.saved) }
}
