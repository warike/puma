import PumaCore
import SwiftUI

/// The Notetaker: Settings, its name and Search in the bar; what comes up today; the notes, a day at a time; and, floating
/// over them, the round record button, or the black bar while a note is recorded. "Started by mistake?" stands in the
/// page, over the notes, with Keep and Discard.
struct NotesPage: View {
    let phone: PhoneApp
    let openSettings: () -> Void
    let openSearch: () -> Void

    var body: some View {
        PageScroll {
            LazyVStack(alignment: .leading, spacing: Space.m) {
                if case .mistaken(let id) = phone.recording {
                    let words = IslandModel.Question.keep(id).words
                    SoftNotice(words.about, title: words.title) {
                        HStack(spacing: Space.s) {
                            Button(words.yes) { phone.keep(isYes: true) }.buttonStyle(.filled())
                            Button(words.no) { phone.keep(isYes: false) }.buttonStyle(.filled())
                        }
                    }
                }
                if case .question(let question) = phone.app.island.card {
                    let words = question.words
                    QuestionCard(title: words.title, about: words.about, no: words.no, yes: words.yes, tip: words.tip) { phone.app.answer(question, isYes: $0) }
                        .pane(.card)
                }
                if !phone.keyboardHasFullAccess {
                    SoftNotice("Full Access lets the keyboard talk to Puma. Nothing leaves this phone.", symbol: "keyboard")
                }
                ComingUp(phone: phone)
                ForEach(phone.days) { day in
                    SectionHeader(day.day.dayTitle).padding(.top, Space.m)
                    ForEach(day.notes) { note in
                        // The note being recorded brings its sheet back.
                        NoteRow(note.shortTitle, stage: stage(of: note)) { if phone.isRecording(note.id) { phone.openSheet() } else { phone.read(note) } }
                    }
                }
            }
            .padding(.horizontal, Space.l).padding(.bottom, Space.l).frame(maxWidth: Metrics.Phone.page).frame(maxWidth: .infinity)
        }
        .floatingFoot { NotesFoot(phone: phone) }
        .centredBar("Notetaker", leading: BarButton("gearshape", "Settings", act: openSettings), trailing: BarButton("magnifyingglass", "Search", act: openSearch))
    }

    private func stage(of note: Note) -> NoteRow.Stage {
        if phone.isRecording(note.id) { return .recording }
        return phone.isWriting(note.id) ? .writing : .saved(time: note.date.time)
    }
}
