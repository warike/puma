import PumaCore
import SwiftUI

/// A note: its title and summary by the phone's own model, then what was said.
struct NotePage: View {
    let phone: PhoneApp

    private var meeting: MeetingModel { phone.app.meeting }

    var body: some View {
        PageScroll {
            VStack(alignment: .leading, spacing: Space.l) {
                Button("Notes") { phone.closeNote() }.buttonStyle(.words())
                Title(meeting.note.name, .page)
                if let summary = meeting.note.summary, !summary.isEmpty {
                    SectionHeader("Summary")
                    MarkdownText(summary)
                } else if let trouble = meeting.trouble {
                    Text(trouble).textStyle(.detail)
                }
                SectionHeader("Transcript")
                Text(verbatim: meeting.note.kind == .dictation ? meeting.note.text : meeting.transcript).textStyle(.reading)
            }
            .padding(Space.page).frame(maxWidth: Metrics.Phone.page, alignment: .leading).frame(maxWidth: .infinity)
        }
    }
}
