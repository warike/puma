import PumaCore
import SwiftUI

/// One note's card in the Notetaker's list: its name and its time, "Recording" while it is made, or "Writing the
/// summary…". It alone reads the work on its note, so a line of a summary written draws the cards, not the list.
struct NoteLine: View {
    let phone: PhoneApp
    let note: Note

    var body: some View {
        NoteRow(note.shortTitle, stage: stage) { phone.read(note) }
    }

    private var stage: NoteRow.Stage {
        if phone.isRecording(note.id) { return .recording }
        return phone.isWriting(note.id) ? .writing : .saved(time: note.date.time)
    }
}
