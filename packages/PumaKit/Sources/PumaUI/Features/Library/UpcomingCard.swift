import PumaCore
import SwiftUI

/// The next meetings, or the way to connect the calendar.
struct UpcomingCard: View {
    private static let most = 4
    let app: AppModel

    private var agenda: AgendaModel { app.agenda }

    var body: some View {
        VStack(alignment: .leading, spacing: Space.m) {
            SectionHeader("Upcoming", tone: .ink)
            if !agenda.isConnected { offer("Connect your calendar", "Names your notes and the people in them, and tells you when a meeting starts", "Connect") { agenda.connect() } }
            else if !agenda.hasAccount { offer("Add your calendar to this Mac", "Google or Outlook, in System Settings, Internet Accounts", "Add") { app.openAccounts() } }
            else if agenda.upcoming.isEmpty { Text("Nothing more today or tomorrow").textStyle(.body, .soft) }
            else { ForEach(agenda.upcoming.prefix(Self.most)) { row($0) } }
        }
        .frame(maxWidth: .infinity, alignment: .leading).padding(Space.l).surface(.side)
    }

    private func offer(_ title: String, _ about: String, _ action: String, act: @escaping () -> Void) -> some View {
        SpreadRow(spacing: Space.m) {
            RowIcon("calendar", look: .calendar)
            VStack(alignment: .leading, spacing: Space.xxs) {
                Text(title).textStyle(.row)
                Text(about).textStyle(.detail, .soft)
            }
        } trailing: {
            Button(action, action: act).buttonStyle(.filled(isMain: true))
        }
    }

    private func row(_ event: MeetingEvent) -> some View {
        SpreadRow(spacing: Space.m) {
            EventMark(isNow: event.start <= Date())
            VStack(alignment: .leading, spacing: Space.xxs) {
                Text(event.title).textStyle(.row).lineLimit(1)
                Text(about(event)).textStyle(.detail, .soft).lineLimit(1)
            }
        } trailing: {
            if let link = event.link { Button("Join") { app.open(link) }.buttonStyle(.filled(height: Metrics.chip)) }
        }
    }

    private func about(_ event: MeetingEvent) -> String {
        let isToday = Calendar.current.isDateInToday(event.start)
        let when = event.start <= Date() ? "Now" : (isToday ? "" : "Tomorrow ") + event.start.time
        let first = event.guests.prefix(3).joined(separator: ", "), more = event.guests.count - 3
        return first.isEmpty ? when : "\(when) • \(first)\(more > 0 ? " +\(more)" : "")"
    }
}
