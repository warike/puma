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
            .padding(Space.m).frame(minHeight: Metrics.touch).contentShape(.rect)
            .slidesOpen { copy; trash }
            .accessibilityElement(children: .combine)
            .accessibilityAction(named: "Copy") { Clipboard.copy(note.text) }
            .accessibilityAction(named: "Move to Trash", delete)
        #endif
    }

    /// On the Mac the time stands in a column before the words; on touch under them, as the lists of the phone have it.
    private func line(@ViewBuilder _ end: () -> some View) -> some View {
        HStack(alignment: .top, spacing: Space.m) {
            #if os(macOS)
            Text(note.date.time).textStyle(.detail, .soft).frame(width: Metrics.timeColumn, alignment: .leading)
            Text(note.text).textStyle(.body).textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading)
            #else
            VStack(alignment: .leading, spacing: Space.xxs) {
                Text(note.text).textStyle(.body).fixedSize(horizontal: false, vertical: true)
                Text(note.date.time).textStyle(.detail, .soft)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            #endif
            end()
        }
    }

    private var copy: some View { CopyButton("Copy", edge: .trailing) { note.text } }
    private var trash: some View { IconButton("trash", "Move to Trash", edge: .trailing, act: delete) }
}

/// The dictations of one day on a card, a line between each, the newest first. The Mac's Home and the phone's Dictation
/// page show them so.
public struct DictationDay: View {
    private let day: NoteDay
    private let delete: (Note) -> Void

    public init(_ day: NoteDay, delete: @escaping (Note) -> Void) {
        self.day = day
        self.delete = delete
    }

    public var body: some View {
        // As far from its header as the Mac's Home had it before it was one part.
        VStack(alignment: .leading, spacing: Space.m) {
            SectionHeader(day.day.dayTitle)
            VStack(spacing: 0) {
                ForEach(day.notes) { note in
                    if note.id != day.notes.first?.id { Hairline() }
                    DictationRow(note: note) { delete(note) }
                }
            }
            .surface(.card)
        }
    }
}
