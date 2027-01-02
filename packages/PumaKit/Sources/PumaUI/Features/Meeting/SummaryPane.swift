import PumaCore
import SwiftUI

/// The summary: being made, written, or waiting for someone to write it, grey until enough was said to write it from.
struct SummaryPane: View {
    let app: AppModel
    let meeting: MeetingModel

    var body: some View {
        PageScroll {
            VStack(alignment: .leading, spacing: Space.xl) {
                if let step = meeting.step { StepCard(step.doing, step: step.rawValue, of: 3) }
                content
            }
            .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, Space.xxl).padding(.vertical, Space.xl)
        }
        .defaultScrollAnchor(.top).fadingEdges(.bottom)
    }

    @ViewBuilder private var content: some View {
        switch meeting.summaryStage {
        case .writing(let draft):
            Group { if draft.isEmpty { WaitingLines() } else { MarkdownText(draft, tone: .faint) } }
                .shimmer().padding(Space.xl).frame(maxWidth: .infinity, alignment: .leading).surface(.draft)
        case .afterTheMeeting: Text("The summary is written when the meeting ends.").textStyle(.body, .soft)
        case .written(let summary):
            MarkdownText(summary)
            HStack(spacing: Space.xs) {
                CopyButton("Copy summary", edge: .leading) { summary }
                if app.preferences.writer != nil { IconButton("arrow.clockwise", "Write it again", edge: .leading) { app.after.summarize(meeting.note.id) }.disabled(!meeting.hasSomethingToRead) }
            }
        case .missing(let trouble): missing(trouble)
        case .waiting: EmptyView()
        }
    }

    @ViewBuilder private func missing(_ trouble: String?) -> some View {
        if let trouble { Text(trouble).textStyle(.body, .alarm) }
        if app.preferences.writer == nil { WriterChoice(isReady: app.isReady) { app.choose($0) }.padding(Space.xl).surface(.quiet) }
        else { Button("Write the summary") { app.after.summarize(meeting.note.id) }.buttonStyle(.filled()).disabled(!meeting.hasSomethingToRead) }
    }
}
