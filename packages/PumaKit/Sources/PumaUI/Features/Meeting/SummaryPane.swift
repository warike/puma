import PumaCore
import SwiftUI

/// The summary: being made, written, or waiting for someone to write it.
struct SummaryPane: View {
    let app: AppModel
    let meeting: MeetingModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.xl) {
                if let step = meeting.step { StepCard(step: step) }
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
                IconButton("arrow.clockwise", "Write it again", edge: .leading) { app.after.summarize(meeting.note.id) }
            }
        } else if meeting.step == nil { missing }
    }

    @ViewBuilder private var missing: some View {
        if let trouble = meeting.trouble { Text(trouble).textStyle(.body, .alarm) }
        if meeting.turns.isEmpty { Text("Nothing was said").textStyle(.body, .soft) }
        else if app.preferences.writer == nil { WriterChoice(isMacReady: app.isReady(.mac)) { app.choose($0) }.padding(Space.xl).surface(.quiet) }
        else { Button("Write the summary") { app.after.summarize(meeting.note.id) }.buttonStyle(.filled()) }
    }
}

/// "Identifying who said what… Step 2 of 3", with the voices being sorted next to it.
private struct StepCard: View {
    let step: AfterCallModel.Step

    private var title: String {
        switch step {
        case .transcript: "Making it accurate…"
        case .speakers: "Identifying who said what…"
        case .summary: "Writing the summary…"
        }
    }

    var body: some View {
        HStack(spacing: Space.m) {
            VStack(alignment: .leading, spacing: Space.xs) {
                Text(title).textStyle(.rowStrong)
                Text("Step \(step.rawValue) of 3").textStyle(.detail, .soft)
            }
            .fixedSize()
            Spacer(minLength: 0)
            SortingPicture()
        }
        .padding(.horizontal, Space.xl).frame(height: Metrics.stepCard).surface(.quiet)
    }
}
