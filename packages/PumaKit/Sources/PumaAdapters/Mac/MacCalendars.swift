#if os(macOS)
import EventKit
import PumaCore

/// The calendars in macOS: Google and Outlook too, once they are added in System Settings.
public final class MacCalendars: CalendarSource {
    private let store = EKEventStore()
    private let access: any MacAccess
    private var observer: (any NSObjectProtocol)?
    private var onChange: (@MainActor (CalendarReading) -> Void)?

    public init(access: any MacAccess) { self.access = access }

    public func start(onChange: @escaping @MainActor (CalendarReading) -> Void) {
        self.onChange = onChange
        guard observer == nil, EKEventStore.authorizationStatus(for: .event) == .fullAccess else { return }
        observer = NotificationCenter.default.addObserver(forName: .EKEventStoreChanged, object: store, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.refresh() }
        }
        refresh()
    }

    public func connect(onAnswer: @escaping @MainActor () -> Void) {
        guard EKEventStore.authorizationStatus(for: .event) != .denied else { return access.open(.calendars) }
        store.requestFullAccessToEvents { [weak self] isAllowed, _ in
            DispatchQueue.main.async {
                if isAllowed, let self, let onChange = self.onChange { self.start(onChange: onChange) }
                onAnswer()
            }
        }
    }

    public func refresh() {
        guard observer != nil else { return }
        let today = Calendar.current.startOfDay(for: Date())
        let twoDays = store.predicateForEvents(withStart: today, end: today.addingTimeInterval(2 * 86_400), calendars: nil)
        let events = store.events(matching: twoDays).filter { !$0.isAllDay && $0.status != .canceled }.map(Self.event)
        let hasAccount = store.calendars(for: .event).contains { [.calDAV, .exchange].contains($0.type) }
        onChange?(CalendarReading(hasAccount: hasAccount, events: events.sorted { $0.start < $1.start }))
    }

    private static func event(_ event: EKEvent) -> MeetingEvent {
        let people = (event.attendees ?? []).filter { !$0.isCurrentUser && ![.room, .resource].contains($0.participantType) }
        let text = [event.url?.absoluteString, event.location, event.notes].compactMap(\.self).joined(separator: "\n")
        return MeetingEvent(id: "\(event.eventIdentifier ?? event.title ?? "")\(event.startDate.timeIntervalSince1970)",
                            title: event.title ?? "Meeting", start: event.startDate, end: event.endDate,
                            guests: people.compactMap(name), link: MeetingEvent.link(in: text))
    }

    private static func name(_ person: EKParticipant) -> String? {
        MeetingEvent.readable(person.name ?? String(person.url.absoluteString.dropFirst("mailto:".count)))
    }
}
#endif
