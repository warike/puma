import PumaCore
import SwiftUI

/// The way back, and what can be done with the whole note.
struct MeetingBar: View {
    let app: AppModel

    private var meeting: MeetingModel { app.meeting }

    var body: some View {
        SpreadRow(spacing: Space.xs) {
            IconButton("chevron.left", "All notes", isTipBelow: true, edge: .leading, isFilled: true) { app.openLibrary() }
        } trailing: {
            MoreMenu {
                NoteMenuItems(transcript: { meeting.transcript }, hasTranscript: !meeting.turns.isEmpty, summary: meeting.note.summary,
                              isFinished: meeting.phase == .done) { app.delete(meeting.note.id) }
            }
            if !app.agenda.isConnected { Button("Connect calendar", systemImage: "calendar") { app.agenda.connect() }.buttonStyle(.filled()) }
            ShareLink(item: meeting.shared) { Text("Share") }.buttonStyle(.filled()).disabled(meeting.phase != .done)
        }
        .padding(.leading, Space.windowButtons).padding(.trailing, Space.m).padding(.top, Space.s)
    }
}
