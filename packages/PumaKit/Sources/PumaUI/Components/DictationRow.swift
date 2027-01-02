import PumaCore
import SwiftUI

/// One dictation: when, and what was said. Its copy and trash show under the pointer on the Mac, and by a swipe to the
/// left on touch; VoiceOver offers both as actions either way.
struct DictationRow: View {
    let note: Note
    let delete: () -> Void
    @State private var isPointed = false

    var body: some View {
        #if os(macOS)
        line {
            HStack(spacing: 0) { copy; trash }.opacity(isPointed ? 1 : 0)
        }
        .padding(Space.m).onPoint { isPointed = $0 }.zIndex(isPointed ? 1 : 0)
        #else
        line { EmptyView() }
            .padding(Space.m).frame(minHeight: Metrics.touch).background(Palette.card).contentShape(.rect)
            .slidesOpen { copy; trash }
            .accessibilityElement(children: .combine)
            .accessibilityAction(named: "Copy") { Clipboard.copy(note.text) }
            .accessibilityAction(named: "Move to Trash", delete)
        #endif
    }

    private func line(@ViewBuilder _ end: () -> some View) -> some View {
        HStack(alignment: .top, spacing: Space.m) {
            Text(note.date.time).textStyle(.detail, .soft).frame(width: Metrics.timeColumn, alignment: .leading)
            Text(note.text).textStyle(.body).textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading)
            end()
        }
    }

    private var copy: some View { CopyButton("Copy", edge: .trailing) { note.text } }
    private var trash: some View { IconButton("trash", "Move to Trash", edge: .trailing, act: delete) }
}
