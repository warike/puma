import PumaCore
import SwiftUI

/// The card of the note being recorded, or whose last words are being written: it alone follows the note as its words
/// come in, so the rest of the list stays as it is.
struct DraftLine: View {
    let phone: PhoneApp
    let id: UUID

    var body: some View {
        if let note = phone.app.notes.note(id) { NoteLine(phone: phone, note: note) }
    }
}
