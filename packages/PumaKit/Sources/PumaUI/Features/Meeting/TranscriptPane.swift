import PumaCore
import SwiftUI

/// What was said, under a bar with how many spoke, how long, a search, the names and a copy.
struct TranscriptPane: View {
    let meeting: MeetingModel

    var body: some View {
        VStack(spacing: Space.s) {
            bar.surface(.side, radius: Metrics.controlRadius).zIndex(1)
            if let news { note(news) }
            if meeting.turns.isEmpty {
                SpreadColumn(spacing: Space.s) {
                    Text(meeting.phase == .done ? "Nothing was said" : "Listening…").textStyle(.live, .soft).padding(.top, Space.xl)
                }
            } else {
                Conversation(meeting.turns, voices: meeting.voices, search: meeting.search ?? "", hit: meeting.hit, offersWayDown: true)
            }
        }
        .padding(.horizontal, Space.xxl).padding(.top, Space.xl)
    }

    private var news: String? {
        switch meeting.phase {
        case .finishing: "Making the transcript more accurate…"
        case .recording where meeting.showsHint: "After the meeting, the transcript gets more accurate"
        case .recording, .done: nil
        }
    }

    private func note(_ text: String) -> some View {
        SpreadRow {
            Text(text).textStyle(.body, .soft)
        } trailing: {
            if meeting.phase == .recording { IconButton("xmark", "Close", edge: .trailing) { meeting.showsHint = false } }
        }
        .banner()
    }

    private var bar: some View {
        SpreadRow(spacing: Space.s, spreads: meeting.search == nil) {
            if let search = meeting.search {
                SearchField("Search transcript…", text: search, edit: { meeting.search = $0 }, next: meeting.nextHit, close: { meeting.search = nil })
                if !search.isEmpty { Text(found).textStyle(.body, .soft).steadyNumbers() }
            } else {
                SectionHeader(facts).steadyNumbers()
            }
        } trailing: {
            if meeting.search == nil { IconButton("magnifyingglass", "Search transcript") { meeting.search = "" } }
            if meeting.phase == .done, !meeting.speakers.isEmpty { IconButton("person.badge.plus", "Assign speakers") { meeting.isAssigning = true } }
            CopyButton("Copy transcript", edge: .trailing) { meeting.transcript }.disabled(meeting.turns.isEmpty)
        }
        .padding(.leading, Space.m).padding(.trailing, Space.s).frame(height: Metrics.transcriptBar)
    }

    private var facts: String {
        let count = meeting.speakerCount, time = meeting.note.seconds.clock
        return count == 0 ? time : "\(count) speaker\(count == 1 ? "" : "s") • \(time)"
    }

    private var found: String { meeting.hits.isEmpty ? "None" : "\(meeting.hitIndex % meeting.hits.count + 1) of \(meeting.hits.count)" }
}
