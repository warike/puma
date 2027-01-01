import PumaCore
import SwiftUI

/// One past meeting in the list, with what can be done with it under the pointer.
struct MeetingRow: View {
    let app: AppModel
    let note: Note

    private var isPointed: Bool { app.library.pointed == note.id }

    var body: some View {
        SpreadRow(spacing: Space.m) {
            RowIcon("doc.text", look: .file)
            VStack(alignment: .leading, spacing: Space.xxs) {
                // A click anywhere opens it; for one who reads the screen, the name is the button.
                Text(note.name).textStyle(.row).lineLimit(1).accessibilityAddTraits(.isButton).accessibilityAction { app.open(note) }
                HStack(spacing: Space.xs) {
                    Text("\(note.date.time) • \(note.seconds.clock)").textStyle(.detail, .soft)
                    if isPointed, note.summary == nil {
                        Button("Write the summary") { app.open(note, summarize: true) }.buttonStyle(.words(isUnderlined: true)).textStyle(.detail)
                            .disabled(!note.hasSomethingToRead)
                    }
                }
            }
        } trailing: {
            if isPointed {
                MoreMenu {
                    MenuItem(.open) { app.open(note) }
                    MenuItem(.copyTranscript) { Clipboard.copy(note.text) }
                    Section { MenuItem(.moveToTrash) { app.delete(note.id) }.disabled(app.notes.draft?.id == note.id) }
                }
            }
        }
        .padding(.horizontal, Space.s).frame(height: Metrics.meetingRow)
        .hoverHighlight { if $0 { app.library.pointed = note.id } }
        .onTapGesture { app.open(note) }
    }
}
