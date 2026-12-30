import PumaCore
import SwiftUI

/// One dictation: when, what was said, and a copy and a trash that show under the pointer.
struct DictationRow: View {
    let note: Note
    let delete: () -> Void
    @State private var isPointed = false

    var body: some View {
        HStack(alignment: .top, spacing: Space.m) {
            Text(note.date.time).textStyle(.detail, .soft).frame(width: Metrics.timeColumn, alignment: .leading)
            Text(note.text).textStyle(.body).textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading)
            HStack(spacing: 0) {
                CopyButton("Copy", edge: .trailing) { note.text }
                IconButton("trash", "Move to Trash", edge: .trailing, act: delete)
            }
            .opacity(isPointed ? 1 : 0)
        }
        .padding(Space.m).onPoint { isPointed = $0 }.zIndex(isPointed ? 1 : 0)
    }
}
