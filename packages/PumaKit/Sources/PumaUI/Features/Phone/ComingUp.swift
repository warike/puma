import PumaCore
import SwiftUI

/// What comes up today: the way to connect the calendar, folded or not; the meetings still to come, each starting its
/// note with a tap; or, when none is left, "All set for the day".
struct ComingUp: View {
    let phone: PhoneApp

    private var agenda: AgendaModel { phone.app.agenda }

    var body: some View {
        SectionHeader("Coming up")
        // Without a calendar to read there is nothing to come: the phone offers to connect one.
        if !agenda.hasAccount {
            CalendarOffer(isFolded: phone.app.preferences.foldsCalendar, connect: { agenda.connect() }, fold: { phone.app.preferences.foldsCalendar = true })
        } else if agenda.upcoming.isEmpty {
            NothingMore("All set for the day")
        } else {
            ForEach(agenda.upcoming) { event in
                Button { phone.startNotetaker(for: event) } label: {
                    EventLine(event.title, about: event.start <= Date() ? "Now" : event.start.time, isNow: event.start <= Date())
                }
                .buttonStyle(.row(height: Metrics.Phone.noteRow)).surface(.card)
            }
        }
    }
}
