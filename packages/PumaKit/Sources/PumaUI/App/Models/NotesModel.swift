import Foundation
import Observation
import PumaCore

/// The one owner of every note: those on disk, and the one being recorded.
@MainActor @Observable public final class NotesModel {
    /// The newest first.
    public private(set) var saved: [Note]
    /// The meeting being recorded. It is not among the others before it has words.
    public private(set) var draft: Note?
    @ObservationIgnored private let store: any NoteStore

    public init(store: any NoteStore) {
        self.store = store
        saved = store.all()
    }

    public var folder: URL { store.folder }
    public func note(_ id: UUID) -> Note? { draft?.id == id ? draft : saved.first { $0.id == id } }

    public func begin(_ note: Note) { draft = note }

    /// Changes a note wherever it is. One that was deleted stays deleted.
    public func edit(_ id: UUID, _ change: (inout Note) -> Void) {
        guard var note = note(id) else { return }
        change(&note)
        if draft?.id == id { draft = note } else { save(note) }
    }

    /// A long meeting survives a crash: what there is so far goes to disk.
    public func saveDraft() { if let draft, !draft.isEmpty { save(draft) } }

    /// The recording is over. False: there was nothing to keep, and the note is gone.
    public func finishDraft() -> Bool {
        guard let note = draft else { return false }
        draft = nil
        guard !note.isEmpty else {
            delete(note.id, toTrash: false)
            return false
        }
        save(note)
        return true
    }

    public func save(_ note: Note) {
        if let index = saved.firstIndex(where: { $0.id == note.id }) {
            guard saved[index] != note else { return }
            saved[index] = note
        } else { saved.insert(note, at: 0) }
        store.save(note)
    }

    public func delete(_ id: UUID, toTrash: Bool = true) {
        saved.removeAll { $0.id == id }
        store.delete(id, toTrash: toTrash)
    }
}
