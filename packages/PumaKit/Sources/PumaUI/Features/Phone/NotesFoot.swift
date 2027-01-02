import PumaCore
import SwiftUI

/// What floats at the foot of the Notetaker: the round record button, or, while a note is recorded, the black bar that
/// the sheet is pulled down into, which reads the sound's levels by itself.
struct NotesFoot: View {
    let phone: PhoneApp

    var body: some View {
        switch phone.foot {
        case .bar(let id): NotesBar(phone: phone, id: id)
        case .start: NotetakerStart(isRecording: false) { phone.startNotetaker() }
        // The sheet is up over the page: neither stands under it.
        case .hidden: EmptyView()
        }
    }
}
