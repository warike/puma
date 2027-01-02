import PumaCore
import SwiftUI

/// The summary: being made, written, or waiting for someone to write it, grey until enough was said to write it from.
struct SummaryPane: View {
    let app: AppModel
    let meeting: MeetingModel

    var body: some View {
        PageScroll {
            SummaryContent(meeting.summaryStage, step: meeting.step.map { ($0.doing, $0.rawValue) }) {
                HStack(spacing: Space.xs) {
                    CopyButton("Copy summary", edge: .leading) { meeting.note.summary ?? "" }
                    if app.preferences.writer != nil { IconButton("arrow.clockwise", "Write it again", edge: .leading) { app.after.summarize(meeting.note.id) }.disabled(!meeting.hasSomethingToRead) }
                }
            } missing: {
                if app.preferences.writer == nil { WriterChoice(isReady: app.isReady) { app.choose($0) }.padding(Space.xl).surface(.quiet) }
                else { Button("Write the summary") { app.after.summarize(meeting.note.id) }.buttonStyle(.filled()).disabled(!meeting.hasSomethingToRead) }
            }
            .padding(.horizontal, Space.xxl).padding(.vertical, Space.xl)
        }
        .defaultScrollAnchor(.top).fadingEdges(.bottom)
    }
}
