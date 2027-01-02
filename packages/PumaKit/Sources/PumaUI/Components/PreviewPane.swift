import PumaCore
import SwiftUI

/// The meeting the pointer is on, at a glance.
struct PreviewPane: View {
    private static let letters = 700
    let note: Note?

    var body: some View {
        ScrollView {
            if let note {
                VStack(alignment: .leading, spacing: Space.s) {
                    Text(note.name).textStyle(.heading)
                    Text("\(note.date.dayTitle) • \(note.date.time)").textStyle(.body, .soft).padding(.bottom, Space.s)
                    MarkdownText(note.summary ?? String(note.text.prefix(Self.letters)), size: .small, tone: note.summary == nil ? .soft : .ink)
                }
                .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, Space.l).padding(.vertical, Space.xxl)
            }
        }
        .givesWayToToasts().pane(.preview)
    }
}
