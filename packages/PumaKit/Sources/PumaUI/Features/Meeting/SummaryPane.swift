import PumaCore
import SwiftUI

/// The summary: being made, written, or waiting for someone to write it, grey until enough was said to write it from.
struct SummaryPane: View {
    let app: AppModel
    let meeting: MeetingModel

    var body: some View {
        PageScroll {
            VStack(alignment: .leading, spacing: Space.xl) {
                if let step = meeting.step { StepCard(title(of: step), step: step.rawValue, of: 3) }
                content
            }
            .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, Space.xxl).padding(.vertical, Space.xl)
        }
        .defaultScrollAnchor(.top).fadingEdges(.bottom)
    }

    @ViewBuilder private var content: some View {
        if meeting.step != nil, app.preferences.writer != nil {
            Group { if meeting.summaryDraft.isEmpty { WaitingLines() } else { MarkdownText(meeting.summaryDraft, tone: .faint) } }
                .shimmer().padding(Space.xl).frame(maxWidth: .infinity, alignment: .leading).surface(.draft)
        } else if meeting.phase == .recording {
            Text("The summary is written when the meeting ends.").textStyle(.body, .soft)
        } else if let summary = meeting.note.summary {
            MarkdownText(summary)
            HStack(spacing: Space.xs) {
                CopyButton("Copy summary", edge: .leading) { summary }
                if app.preferences.writer != nil { IconButton("arrow.clockwise", "Write it again", edge: .leading) { app.after.summarize(meeting.note.id) }.disabled(!meeting.hasSomethingToRead) }
            }
        } else if meeting.step == nil { missing }
    }

    @ViewBuilder private var missing: some View {
        if let trouble = meeting.trouble { Text(trouble).textStyle(.body, .alarm) }
        if app.preferences.writer == nil { WriterChoice(isReady: app.isReady) { app.choose($0) }.padding(Space.xl).surface(.quiet) }
        else { Button("Write the summary") { app.after.summarize(meeting.note.id) }.buttonStyle(.filled()).disabled(!meeting.hasSomethingToRead) }
    }

    private func title(of step: AfterCallModel.Step) -> String {
        switch step {
        case .transcript: "Making it accurate…"
        case .speakers: "Identifying who said what…"
        case .summary: "Writing the summary…"
        }
    }
}
