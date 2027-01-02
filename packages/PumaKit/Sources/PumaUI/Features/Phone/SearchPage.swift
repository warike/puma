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
        let found = search.found
        return PageScroll {
            LazyVStack(alignment: .leading, spacing: Space.m) {
                if !search.hasWords {
                    EmptyPicture("Find your notes", words: "Search the titles and every word that was said.").padding(.top, Space.xxl + Space.xxl + Space.xxl)
                } else if !found.isEmpty {
                    SectionHeader(found.count == 1 ? "1 result" : "\(found.count) results")
                    ForEach(found) { item in
                        NoteRow(item.note.shortTitle, stage: .found(day: item.note.date.dayTitle, glimpse: item.glimpse), isOpen: phone.reading == item.id) { open(item.note) }
                    }
                } else if !search.isLooking {
                    Text("Nothing with “\(search.text)”").textStyle(.body, .soft)
                }
            }
            .padding(.horizontal, Space.l).padding(.vertical, Space.l).frame(maxWidth: Metrics.Phone.page, alignment: .leading).frame(maxWidth: .infinity)
        }
    }

    private func open(_ note: Note) {
        if place == .page { search.close() }
        phone.read(note)
    }
}
