import PumaCore
import SwiftUI

/// A note on the iPhone and the iPad: the Mac's heading, when and how long, and its three pages in the system's segmented
/// control, as the Mac's note has them. The three dots hold what the Mac's note can do.
struct NotePage: View {
    let phone: PhoneApp
    @Bindable var meeting: MeetingModel

    init(phone: PhoneApp) {
        self.phone = phone
        meeting = phone.app.meeting
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Space.l) {
            VStack(alignment: .leading, spacing: Space.xs) {
                TitleField(meeting.note.shortTitle, text: meeting.note.title ?? "") { meeting.edit(title: $0) }.id(meeting.id)
                Text(facts).textStyle(.detail, .soft)
            }
            PartTabs("Pages of the note", selection: $meeting.tab, parts: [(.thoughts, "My thoughts"), (.transcript, "Transcript"), (.summary, "Summary")])
            PageSwitch(meeting.tab) { page }
        }
        .padding(.horizontal, Space.l).padding(.top, Space.l)
        .frame(maxWidth: Metrics.Phone.page, maxHeight: .infinity, alignment: .topLeading).frame(maxWidth: .infinity)
        .barMenu {
            NoteMenuItems(transcript: { meeting.transcript }, hasTranscript: !meeting.turns.isEmpty, summary: meeting.note.summary, share: .init(meeting.note, voices: meeting.voices),
                          isFinished: meeting.phase == .done) { phone.delete(meeting.note.id) }
        }
    }

    /// "Yesterday • 16:40 • 24 min".
    private var facts: String {
        let note = meeting.note
        return [note.date.dayTitle, note.date.time, note.seconds.minutes].joined(separator: " • ")
    }

    @ViewBuilder private var page: some View {
        switch meeting.tab {
        case .thoughts: LongTextField("My thoughts", text: meeting.note.thoughts ?? "") { meeting.edit(thoughts: $0) }.id(meeting.id)
        case .transcript:
            if meeting.turns.isEmpty {
                Text(meeting.phase == .done ? "Nothing was said" : "Listening…").textStyle(.live, .soft)
            } else {
                Conversation(meeting.turns, voices: meeting.voices, offersWayDown: true)
            }
        case .summary:
            // The Mac's summary page, in the phone's room: no choice of writer, since the phone writes with its own model only.
            PageScroll {
                SummaryContent(meeting.summaryStage, step: meeting.step.map { ($0.doing, $0.rawValue) }) {} missing: {
                    // No grey button: either it can be pressed, or one line says why not.
                    if let wait = phone.summaryWait {
                        Hint(wait.words, symbol: "info.circle")
                    } else {
                        Button("Write the summary") { phone.app.after.summarize(meeting.note.id) }.buttonStyle(.filled(height: Metrics.touch))
                    }
                }
            }
        }
    }
}
