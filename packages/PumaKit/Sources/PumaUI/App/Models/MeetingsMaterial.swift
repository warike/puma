import Foundation
import PumaCore

/// What a model reads for a question about every meeting. On a big library the search reads every transcript, which
/// takes longer than a frame, so it runs away from the main thread.
@MainActor struct MeetingsMaterial {
    let notes: NotesModel
    let meaning: any MeaningService

    func callAsFunction(_ question: String) async -> Material.Parts {
        await Self.make(notes.saved.filter(Self.isRead), question: question, meaning: meaning)
    }

    /// A meeting of fewer words than a model needs is left out.
    var hasSomethingToRead: Bool { notes.saved.contains(where: Self.isRead) }

    private static func isRead(_ note: Note) -> Bool { note.kind == .notetaker && note.hasSomethingToRead }

    /// Meaning is asked only when not everything fits, since then the search chooses what is sent.
    @concurrent private static func make(_ notes: [Note], question: String, meaning: any MeaningService) async -> Material.Parts {
        let closeness = Material.fits(notes) ? [:] : await meaning.closeness(of: question, to: Material.gists(notes))
        return Material.allMeetings(notes, question: question, closeness: closeness)
    }
}
