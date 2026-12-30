import Foundation
import Observation
import PumaCore

/// The meetings of today and tomorrow, from the calendars on this Mac.
@MainActor @Observable public final class AgendaModel {
    private static let look = Duration.seconds(20)
    private static let looksUntilRefresh = 15

    /// Nil until the person connected their calendar.
    public private(set) var reading: CalendarReading?
    /// A call is about to start.
    @ObservationIgnored var onSoon: (MeetingEvent) -> Void = { _ in }
    /// The person answered macOS's question about the calendar.
    @ObservationIgnored var onAnswer: () -> Void = {}
    @ObservationIgnored private var told: Set<String> = []
    @ObservationIgnored private var looks = 0
    @ObservationIgnored private var looking: Task<Void, Never>?
    private let source: any CalendarSource

    public init(source: any CalendarSource) { self.source = source }

    public var isConnected: Bool { reading != nil }
    public var hasAccount: Bool { reading?.hasAccount == true }
    public var current: MeetingEvent? { MeetingEvent.current(in: events, at: Date()) }
    public var upcoming: [MeetingEvent] { events.filter { $0.end > Date() } }
    private var events: [MeetingEvent] { reading?.events ?? [] }

    func start() {
        source.start { [weak self] in self?.reading = $0 }
        looking = every(Self.look) { [weak self] in self?.check(at: Date()) }
    }

    public func connect() { if !isConnected { source.connect { [weak self] in self?.onAnswer() } } }

    /// Each call is announced once.
    func check(at now: Date) {
        looks += 1
        if looks.isMultiple(of: Self.looksUntilRefresh) { source.refresh() }
        for event in events where event.isSoon(at: now) && told.insert(event.id).inserted { onSoon(event) }
    }
}
