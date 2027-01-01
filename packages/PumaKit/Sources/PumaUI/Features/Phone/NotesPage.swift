import PumaCore
import SwiftUI

/// The phone's one screen: the notes, what the keyboard may do, and the big button that starts the notetaker.
struct NotesPage: View {
    let phone: PhoneApp

    var body: some View {
        SpreadColumn(alignment: .leading, spacing: Space.l) {
            PageScroll {
                VStack(alignment: .leading, spacing: Space.l) {
                    HStack(spacing: Space.s) {
                        BrandMark()
                        Title("Puma", .app)
                    }
                    if case .question(let question) = phone.app.island.card {
                        let words = question.words
                        QuestionCard(title: words.title, about: words.about, no: words.no, yes: words.yes, tip: words.tip) { phone.app.answer(question, isYes: $0) }
                            .pane(.card)
                    }
                    ForEach(phone.days) { day in
                        SectionHeader(day.day.dayTitle)
                        LineCard {
                            ForEach(day.notes) { note in NoteLine(time: note.date.time, text: note.shortTitle) { phone.read(note) } }
                        }
                    }
                }
                .padding(Space.page).frame(maxWidth: Metrics.Phone.page).frame(maxWidth: .infinity)
            }
        } bottom: {
            VStack(alignment: .leading, spacing: Space.l) {
                // Until the keyboard has Full Access. In line with the button under it: as wide, with the same margins.
                if !phone.keyboardHasFullAccess {
                    IconNote("Full Access lets the keyboard talk to Puma. Nothing leaves this phone.", symbol: "keyboard")
                        .frame(maxWidth: Metrics.Phone.start, alignment: .leading).padding(.horizontal, Space.l).frame(maxWidth: .infinity)
                }
                BigStart("Start Notetaker", symbol: "record.circle", note: "Hears the room, not the other side of a phone call.") { phone.startNotetaker() }
            }
            .padding(.bottom, Space.xl)
        }
    }
}
