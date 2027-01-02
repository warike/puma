import PumaCore
import SwiftUI

/// The search of the notes: a picture that says what it finds until words are typed, then the notes found, the best
/// first, each with the words around what was typed. On the iPhone it stands in a sheet, whose field is the system's; on
/// the iPad in the list's column, under the list's own field. A note opened from the sheet closes it.
struct SearchPage: View {
    let phone: PhoneApp
    let place: SearchPlace

    private var search: NoteSearch { phone.search }

    var body: some View {
        PageScroll {
            VStack(alignment: .leading, spacing: Space.m) {
                if !search.hasWords {
                    EmptyPicture("Find your notes", words: "Search the titles and every word that was said.").padding(.top, Space.xxl + Space.xxl)
                } else if !search.hits.isEmpty {
                    SectionHeader(search.hits.count == 1 ? "1 result" : "\(search.hits.count) results")
                    ForEach(search.hits) { hit in
                        if let note = phone.app.notes.note(hit.id) {
                            NoteRow(note.shortTitle, stage: .found(day: note.date.dayTitle, glimpse: hit.glimpse), isOpen: phone.reading == note.id) { open(note) }
                        }
                    }
                } else if !search.isLooking {
                    Text("Nothing with “\(search.text)”").textStyle(.body, .soft)
                }
            }
            .padding(.horizontal, Space.page).padding(.vertical, Space.l).frame(maxWidth: Metrics.Phone.page, alignment: .leading).frame(maxWidth: .infinity)
        }
    }

    private func open(_ note: Note) {
        if place == .page { search.close() }
        phone.read(note)
    }
}
