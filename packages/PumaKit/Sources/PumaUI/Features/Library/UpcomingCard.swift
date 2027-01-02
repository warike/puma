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
            if !agenda.isConnected { ConnectOffer("Connect your calendar", about: "Names your notes and the people in them, and tells you when a meeting starts", action: "Connect") { agenda.connect() } }
            else if !agenda.hasAccount { ConnectOffer("Add your calendar to this Mac", about: "Google or Outlook, in System Settings, Internet Accounts", action: "Add") { app.openAccounts() } }
            else if agenda.upcoming.isEmpty { Text("Nothing more today or tomorrow").textStyle(.body, .soft) }
            else { ForEach(agenda.upcoming.prefix(Self.most)) { row($0) } }
        }
        .frame(maxWidth: .infinity, alignment: .leading).padding(Space.l).surface(.side)
    }

    private func row(_ event: MeetingEvent) -> some View {
        EventLine(event.title, about: about(event), isNow: event.start <= Date()) {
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
