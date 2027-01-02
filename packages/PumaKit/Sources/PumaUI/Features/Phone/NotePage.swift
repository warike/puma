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
                TitleField("New note", text: meeting.note.title ?? meeting.note.shortTitle) { meeting.edit(title: $0) }.id(meeting.id)
                Text(facts).textStyle(.detail, .soft)
            }
            PartTabs("Pages of the note", selection: $meeting.tab, parts: [(.thoughts, "My thoughts"), (.transcript, "Transcript"), (.summary, "Summary")])
            PageSwitch(meeting.tab) { page }
        }
        .padding(.horizontal, Space.page).padding(.top, Space.l)
        .frame(maxWidth: Metrics.Phone.page, maxHeight: .infinity, alignment: .topLeading).frame(maxWidth: .infinity)
        .toolbar { ToolbarItem(placement: .primaryAction) { more } }
    }

    /// "Yesterday • 16:40 • 24 min".
    private var facts: String {
        let note = meeting.note
        return [note.date.dayTitle, note.date.time, note.seconds.minutes].joined(separator: " • ")
    }

    /// What the Mac's note can do, in the same words and order.
    private var more: some View {
        MoreMenu {
            MenuItem(.copyTranscript) { Clipboard.copy(meeting.transcript) }.disabled(meeting.turns.isEmpty)
            MenuItem(.copySummary) { Clipboard.copy(meeting.note.summary ?? "") }.disabled(meeting.note.summary == nil)
            ShareLink(item: meeting.shared) { Text("Share") }.disabled(meeting.phase != .done)
            Section { MenuItem(.moveToTrash) { phone.delete(meeting.note.id) }.disabled(meeting.phase != .done) }
        }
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
        case .summary: PageScroll { summary.frame(maxWidth: .infinity, alignment: .leading) }
        }
    }

    /// The Mac's summary page, in the phone's room: no choice of writer, since the phone writes with its own model only.
    private var summary: some View {
        VStack(alignment: .leading, spacing: Space.l) {
            if let step = meeting.step { StepCard(step.doing, step: step.rawValue, of: 3) }
            switch meeting.summaryStage {
            case .writing(let draft): Group { if draft.isEmpty { WaitingLines() } else { MarkdownText(draft, tone: .faint) } }.shimmer()
            case .afterTheMeeting: Text("The summary is written when the meeting ends.").textStyle(.body, .soft)
            case .written(let summary): MarkdownText(summary)
            case .missing(let trouble):
                if let trouble { Text(trouble).textStyle(.body, .alarm) }
                if phone.app.preferences.writer != nil {
                    Button("Write the summary") { phone.app.after.summarize(meeting.note.id) }.buttonStyle(.filled()).disabled(!meeting.hasSomethingToRead)
                }
            case .waiting: EmptyView()
            }
        }
    }
}
