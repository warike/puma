import Foundation
import Observation
import PumaCore

/// The meeting on screen: being recorded, being finished, or written down. It knows which note that is and how it is
/// looked at; the note itself belongs to `NotesModel`.
@MainActor @Observable public final class MeetingModel {
    public enum Phase: Sendable { case recording, finishing, done }
    public enum Tab: Sendable, CaseIterable { case thoughts, transcript, summary }
    /// Which note is on screen, or none yet; Assign speakers opens over it.
    public enum Shown: Equatable, Sendable {
        case nothing, note(UUID), assigning(UUID)

        public var id: UUID? {
            switch self {
            case .nothing: nil
            case .note(let id), .assigning(let id): id
            }
        }
    }

    /// How the note on screen is looked at.
    public struct Look: Equatable, Sendable {
        /// The line about accuracy, until it is closed.
        public var showsHint = true
        /// What is searched for in the transcript; nil: not searching.
        public var search: String?
        public var hitIndex = 0
    }

    /// The note on screen and its look, which only `after(_:)` moves, together. Another note comes with a fresh look;
    /// the same one keeps its own. The model keeps the two parts apart only so that typing a search redraws what
    /// shows the search, not the page, as before.
    struct Screen: Equatable, Sendable {
        var shown = Shown.nothing
        var look = Look()

        enum Move: Equatable, Sendable { case show(UUID), hint(Bool), assign(Bool), search(String?), nextHit }

        /// Where `move` takes the screen; nil: it is refused and nothing changes. With no note, only showing one moves;
        /// Assign speakers opens only when closed and closes only when open.
        func after(_ move: Move) -> Self? {
            switch (shown, move) {
            case (_, .show(let id)): id == shown.id ? self : Self(shown: .note(id))
            case (.nothing, _): nil
            case (.note(let id), .assign(true)): Self(shown: .assigning(id), look: look)
            case (.assigning(let id), .assign(false)): Self(shown: .note(id), look: look)
            case (_, .assign): nil
            case (_, .hint(let shows)): changing { $0.showsHint = shows }
            case (_, .search(let text)): changing { look in
                if look.search != text { look.hitIndex = 0 }
                look.search = text
            }
            case (_, .nextHit): changing { $0.hitIndex += 1 }
            }
        }

        private func changing(_ change: (inout Look) -> Void) -> Self {
            var next = self
            change(&next.look)
            return next
        }
    }

    public var tab = Tab.transcript
    public private(set) var shown = Shown.nothing
    public private(set) var look = Look()
    /// What has been said so far, while it records.
    var live: [Turn] = []

    @ObservationIgnored private let blank = Note(kind: .notetaker)
    private let notes: NotesModel
    private let preferences: Preferences
    private let recorder: Recorder
    private let after: AfterCallModel

    init(notes: NotesModel, preferences: Preferences, recorder: Recorder, after: AfterCallModel) {
        self.notes = notes
        self.preferences = preferences
        self.recorder = recorder
        self.after = after
    }

    /// Puts a note on screen, as if it was not looked at before.
    func show(_ id: UUID, tab: Tab) {
        move(.show(id))
        self.tab = tab
    }

    public var id: UUID? { shown.id }
    /// The line about accuracy, until it is closed.
    public var showsHint: Bool {
        get { look.showsHint }
        set { move(.hint(newValue)) }
    }
    public var isAssigning: Bool {
        get { if case .assigning = shown { true } else { false } }
        set { move(.assign(newValue)) }
    }
    /// What is searched for in the transcript; nil: not searching.
    public var search: String? {
        get { look.search }
        set { move(.search(newValue)) }
    }
    public var hitIndex: Int { look.hitIndex }

    public var note: Note { id.flatMap(notes.note) ?? blank }
    public var phase: Phase {
        guard let id, notes.draft?.id == id else { return .done }
        return recorder.mode == .noting ? .recording : .finishing
    }
    public var hears: Bool { recorder.hears }
    public var turns: [Turn] { phase == .done ? note.shownTurns : live }

    /// What a note's summary page shows, the Mac's and the phone's alike.
    public enum SummaryStage: Equatable, Sendable {
        /// A writer is at it: what it wrote so far, empty until its first words.
        case writing(draft: String)
        /// It is written when the meeting ends.
        case afterTheMeeting
        case written(String)
        /// There is none: why the last try failed, if it did.
        case missing(trouble: String?)
        /// The transcript is being made ready, and nobody is chosen to write.
        case waiting
    }

    public var summaryStage: SummaryStage {
        if step != nil, preferences.writer != nil { return .writing(draft: summaryDraft) }
        if phase == .recording { return .afterTheMeeting }
        if let summary = note.summary { return .written(summary) }
        return step == nil ? .missing(trouble: trouble) : .waiting
    }

    public var step: AfterCallModel.Step? { phase == .finishing ? .transcript : work?.step }
    public var summaryDraft: String { work?.draft ?? "" }
    public var trouble: String? { id.flatMap { after.troubles[$0] } }
    private var work: AfterCallModel.Work? { id.flatMap { after.work[$0] } }

    /// While it records there is one "You" and one "Them"; the names come with the finished note.
    public var voices: Voices { Voices(names: note.names, me: phase == .done ? preferences.me : "") }
    public var speakers: [String] { Voices.of(turns) }
    public var speakerCount: Int { Set(speakers.map(voices.shown)).count }

    public var hits: [Int] { Transcript.hits(of: search ?? "", in: turns) }
    public var hit: Int? { hits.isEmpty ? nil : hits[hitIndex % hits.count] }
    public func nextHit() { move(.nextHit) }

    public var transcript: String { Transcript.text(turns, voices: voices) }
    public var shared: String { Material.shared(note, voices: voices) }
    /// Enough has been said, or typed, for a model to read; while it records, as soon as it has.
    public var hasSomethingToRead: Bool { Note.hasSomethingToRead(said: turns, thoughts: note.thoughts) }
    var material: Material.Parts { Material.meeting(note, turns: turns, me: preferences.me) }

    public func edit(title: String) { edit { $0.title = title } }
    public func edit(thoughts: String) { edit { $0.thoughts = thoughts } }
    private func edit(_ change: (inout Note) -> Void) { if let id { notes.edit(id, change) } }

    /// The names from "Assign speakers".
    public func name(_ typed: [String: String]) {
        let names = Names.given(typed, turns: turns, me: preferences.me)
        preferences.remember(names.values)
        edit { Names.rename(&$0, to: names, me: preferences.me) }
        isAssigning = false
    }

    /// The one place the note on screen and its look move. Each part is written only when it changes.
    private func move(_ move: Screen.Move) {
        guard let next = Screen(shown: shown, look: look).after(move) else { return }
        if next.shown != shown { shown = next.shown }
        if next.look != look { look = next.look }
    }

    /// Everyone a speaker may be: you, the invited, and people named before.
    public var knownPeople: [String] { [preferences.me] + (note.guests ?? []) + preferences.people }
    public var me: String { preferences.me }
}
