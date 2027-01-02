import PumaCore
import SwiftUI

/// What floats at the foot of the Notetaker: the round record button, or, while a note is recorded, the black bar that
/// the sheet is pulled down into. It alone reads the sound's levels, so the notes do not draw again with them.
struct NotesFoot: View {
    let phone: PhoneApp

    var body: some View {
        if case .recording(let id, _) = phone.recording {
            RecordingBar(name: phone.app.notes.note(id)?.shortTitle ?? "", since: phone.app.recorder.startedAt, levels: phone.app.recorder.levels,
                         open: { phone.openSheet() }, stop: { phone.stopNotetaker() })
                .frame(maxWidth: Metrics.Phone.start).padding(.horizontal, Space.l)
        } else {
            NotetakerStart(isRecording: false) { phone.startNotetaker() }
        }
    }
}
