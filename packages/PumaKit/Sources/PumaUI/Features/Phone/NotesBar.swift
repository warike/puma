import PumaCore
import SwiftUI

/// The black bar the recording's sheet was pulled down into, at the foot of the Notetaker, named by its note. It alone
/// reads the sound's levels, so neither the notes nor the toasts over it draw again with them.
struct NotesBar: View {
    let phone: PhoneApp
    let id: UUID

    var body: some View {
        RecordingBar(name: phone.app.notes.note(id)?.shortTitle ?? "", since: phone.app.recorder.startedAt, levels: phone.app.recorder.levels,
                     open: { phone.openSheet() }, stop: { phone.stopNotetaker() })
            .frame(maxWidth: Metrics.Phone.page).padding(.horizontal, Space.l)
    }
}
