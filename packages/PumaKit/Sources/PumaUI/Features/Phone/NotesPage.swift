import PumaCore
import SwiftUI

/// The Notetaker: Settings, its name and Search in the bar; what comes up today; the notes, a day at a time; and, floating
/// over them, the round record button, or the black bar while a note is recorded. "Started by mistake?" stands in the
/// page, over the notes, with Keep and Discard.
struct NotesPage: View {
    let phone: PhoneApp

    var body: some View {
        PageScroll {
            LazyVStack(alignment: .leading, spacing: Space.m) {
                if case .mistaken(let id) = phone.recording {
                    let words = IslandModel.Question.keep(id).words
                    // Room around it, so it does not stand against the notes.
                    SoftNotice(words.about, title: words.title) {
                        NoticeAnswers(yes: words.yes, no: words.no) { phone.keep(isYes: $0) }
                    }
                    .padding(.vertical, Space.m)
                }
                if case .question(let question) = phone.app.island.card {
                    let words = question.words
                    QuestionCard(title: words.title, about: words.about, no: words.no, yes: words.yes, tip: words.tip) { phone.app.answer(question, isYes: $0) }
                        .pane(.card)
                }
                if !phone.keyboardHasFullAccess {
                    // The same room around it as the mistake's notice, clear of the header and of Coming up.
                    SoftNotice("Full Access lets the keyboard talk to Puma. Nothing leaves this phone.", symbol: "keyboard")
                        .padding(.vertical, Space.m)
                }
                ComingUp(phone: phone)
                // The note being recorded stands first, under today, in a line of its own that alone follows its words.
                if let drafting = phone.drafting {
                    SectionHeader(Date().dayTitle).padding(.top, Space.m)
                    DraftLine(phone: phone, id: drafting)
                }
                ForEach(phone.days) { day in
                    if phone.drafting == nil || !Calendar.current.isDateInToday(day.day) { SectionHeader(day.day.dayTitle).padding(.top, Space.m) }
                    ForEach(day.notes) { note in NoteLine(phone: phone, note: note) }
                }
            }
            .padding(.horizontal, Space.l).padding(.bottom, Space.l).frame(maxWidth: Metrics.Phone.page).frame(maxWidth: .infinity)
        }
        .floatingFoot { NotesFoot(phone: phone) }
        .pageBar("Notetaker", leading: BarButton("gearshape", "Settings") { phone.showSettings(true, over: .notetaker) },
                 trailing: BarButton("magnifyingglass", "Search") { phone.search.open() })
    }
}
