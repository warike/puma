import PumaCore
import SwiftUI

/// The phone's one screen: the notes, what the keyboard may do, and the round button that starts the notetaker.
struct NotesPage: View {
    let phone: PhoneApp

    var body: some View {
        SpreadColumn(alignment: .leading, spacing: Space.l) {
            PageScroll {
                VStack(alignment: .leading, spacing: Space.l) {
                    SpreadRow(spacing: Space.s) {
                        BrandMark()
                        Title("Puma", .app)
                    } trailing: {
                        IconButton("magnifyingglass", "Search notes") { phone.search.open() }
                    }
                    if case .question(let question) = phone.app.island.card {
                        let words = question.words
                        QuestionCard(title: words.title, about: words.about, no: words.no, yes: words.yes, tip: words.tip) { phone.app.answer(question, isYes: $0) }
                            .pane(.card)
                    }
                    ForEach(phone.days) { day in
                        SectionHeader(day.day.dayTitle)
                        ForEach(day.notes) { note in NoteRow(note.shortTitle, stage: .saved(time: note.date.time)) { phone.read(note) } }
                    }
                }
                .padding(Space.page).frame(maxWidth: Metrics.Phone.page).frame(maxWidth: .infinity)
            }
        } bottom: {
            VStack(alignment: .leading, spacing: Space.l) {
                // Until the keyboard has Full Access. In line with the button under it: as wide, with the same margins.
                if !phone.keyboardHasFullAccess {
                    SoftNotice("Full Access lets the keyboard talk to Puma. Nothing leaves this phone.", symbol: "keyboard")
                        .frame(maxWidth: Metrics.Phone.start, alignment: .leading).padding(.horizontal, Space.l).frame(maxWidth: .infinity)
                }
                SoftNotice("Hears the room, not the other side of a phone call.", symbol: "ear")
                    .frame(maxWidth: Metrics.Phone.start).padding(.horizontal, Space.l).frame(maxWidth: .infinity)
                NotetakerStart(isRecording: false) { phone.startNotetaker() }.frame(maxWidth: .infinity)
            }
            .padding(.bottom, Space.xl)
        }
    }
}
