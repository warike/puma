import Foundation
import Observation
import PumaCore

/// The meeting on screen: being recorded, being finished, or written down. It knows which note that is and how it is
/// looked at; the note itself belongs to `NotesModel`.
@MainActor @Observable public final class MeetingModel {
    public enum Phase: Sendable { case recording, finishing, done }
    public enum Tab: Sendable, CaseIterable { case thoughts, transcript, summary }

    public private(set) var id: UUID?
    public var tab = Tab.transcript
    /// The line about accuracy, until it is closed.
    public var showsHint = true
    public var isAssigning = false
    /// What is searched for in the transcript; nil: not searching.
    public var search: String? { didSet { if search != oldValue { hitIndex = 0 } } }
    public private(set) var hitIndex = 0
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
        if self.id != id {
            showsHint = true
            isAssigning = false
            search = nil
        }
        self.id = id
        self.tab = tab
    }

    public var note: Note { id.flatMap(notes.note) ?? blank }
    public var phase: Phase {
        guard let id, notes.draft?.id == id else { return .done }
        return recorder.mode == .noting ? .recording : .finishing
    }
    public var hears: Bool { recorder.hears }
    public var turns: [Turn] { phase == .done ? note.shownTurns : live }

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
    public func nextHit() { hitIndex += 1 }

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

    /// Everyone a speaker may be: you, the invited, and people named before.
    public var knownPeople: [String] { [preferences.me] + (note.guests ?? []) + preferences.people }
    public var me: String { preferences.me }
}
