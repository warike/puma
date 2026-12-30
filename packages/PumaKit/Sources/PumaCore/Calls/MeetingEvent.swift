import Foundation

/// A meeting in the person's calendar.
public struct MeetingEvent: Identifiable, Hashable, Sendable {
    public let id: String
    public let title: String
    public let start: Date
    public let end: Date
    /// Everyone invited but you.
    public let guests: [String]
    /// Where the call is.
    public let link: URL?

    public init(id: String, title: String, start: Date, end: Date, guests: [String] = [], link: URL? = nil) {
        self.id = id
        self.title = title
        self.start = start
        self.end = end
        self.guests = guests
        self.link = link
    }

    /// The meeting going on at `now`. One with other people in it goes before a block of your own time.
    public static func current(in events: [MeetingEvent], at now: Date) -> MeetingEvent? {
        let going = events.filter { $0.start.addingTimeInterval(-600) <= now && now < $0.end }
        let nearest = { (one: MeetingEvent, other: MeetingEvent) in one.distance(to: now) < other.distance(to: now) }
        return going.filter { !$0.guests.isEmpty || $0.link != nil }.min(by: nearest) ?? going.min(by: nearest)
    }

    /// A call that begins within two minutes.
    public func isSoon(at now: Date) -> Bool { link != nil && start > now && start.timeIntervalSince(now) <= 120 }

    private func distance(to now: Date) -> Double { abs(start.timeIntervalSince(now)) }

    /// Many invitations only carry an address: anna.smit@example.com is Anna Smit.
    public static func readable(_ name: String) -> String? {
        guard let at = name.firstIndex(of: "@") else { return name.isEmpty ? nil : name }
        let words = name[..<at].split { !$0.isLetter }
        return words.isEmpty ? nil : words.map(\.localizedCapitalized).joined(separator: " ")
    }

    /// The first link to a call in an invitation.
    public static func link(in text: String) -> URL? {
        let hosts = [#"meet\.google\.com/[a-z]"#, #"([\w-]+\.)*zoom\.us/(j|my|w)/"#, #"teams\.(microsoft|live)\.com/"#, #"[\w-]+\.webex\.com/"#, #"whereby\.com/"#]
        let pattern = "https://(\(hosts.joined(separator: "|")))[^\\s<>\"')]*"
        return text.range(of: pattern, options: .regularExpression).flatMap { URL(string: String(text[$0])) }
    }
}
