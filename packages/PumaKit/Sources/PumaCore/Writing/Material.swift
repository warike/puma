import Foundation

/// What a model gets to read of the person's meetings.
public enum Material {
    /// As much as fits: a model reads no more than this many letters at once.
    private static let limit = 150_000
    private static let withoutSummary = 4_000
    /// When not everything fits: this many meetings in full, each with this many passages of its transcript.
    private static let best = 15, passages = 2
    /// A model of meaning reads about this much of a meeting.
    private static let gist = 1_000

    /// What a model reads, in two parts: what is known (the meeting, its guests, the person's own notes), kept whole, and what
    /// was said, which a model that reads only a few pages at a time may boil down.
    public struct Parts: Sendable, Equatable {
        public let known: String
        public let said: String

        public init(known: String = "", said: String) {
            self.known = known
            self.said = said
        }

        /// As every writer reads it.
        public var text: String { known.isEmpty ? said : "\(known)\n\(said)" }
    }

    public static func meeting(_ note: Note, turns: [Turn]? = nil, me: String) -> Parts {
        let voices = Voices(names: note.names, me: me), said = turns ?? note.turns ?? []
        let transcript = said.isEmpty ? note.text : Transcript.text(said, voices: voices)
        let known = [
            "Meeting: \(line(note))",
            note.guests.flatMap { $0.isEmpty ? nil : "Invited: \($0.joined(separator: ", "))" },
            note.thoughts.flatMap { $0.isEmpty ? nil : "The person's own notes:\n\($0)" },
            "Transcript (\"\(voices.plain(Side.room.rawValue))\" is the person you write for):",
        ].compactMap(\.self).joined(separator: "\n\n")
        return Parts(known: known, said: transcript)
    }

    /// Everything, newest first, when it fits. When it does not: a line for every meeting, so a question can count them,
    /// and the meetings that best match the question, each with its summary and the passages that answer it.
    public static func allMeetings(_ notes: [Note], question: String, closeness: [UUID: Double] = [:], today: Date = Date()) -> Parts {
        let meetings = notes.filter { $0.kind == .notetaker }
        let day = "Today is \(today.formatted(date: .complete, time: .omitted)).\n"
        if meetings.isEmpty { return Parts(known: day, said: "There are no meetings yet.") }
        if fits(meetings) { return Parts(known: day, said: meetings.map(whole).joined()) }
        var out = "", size = 0, listed = 0
        func add(_ text: String) -> Bool {
            guard size + text.count <= limit else { return false }
            out += text
            size += text.count
            return true
        }
        _ = add("Every meeting, newest first, with its title and date (\(meetings.count)):\n")
        while listed < meetings.count, add("- \(line(meetings[listed]))\n") { listed += 1 }
        if listed < meetings.count { out += "\(meetings.count - listed) older meetings are left out: they do not fit.\n" }
        let search = MeetingSearch(question)
        _ = add("\nThe meetings closest to the question, with what was said about it:\n\n")
        for note in search.best(meetings, count: best, closeness: closeness) {
            let said = search.passages(of: note, count: passages).map { "Said:\n\($0)\n" }.joined()
            guard add("## \(line(note))\n\(start(note))\n\(said)\n") else { break }
        }
        return Parts(known: day, said: out)
    }

    /// Whether every meeting goes in whole, so nothing needs to be searched.
    public static func fits(_ notes: [Note]) -> Bool {
        notes.filter { $0.kind == .notetaker }.reduce(0) { $0 + whole($1).count } <= limit
    }

    /// What tells each meeting's meaning, by its id: its title and the start of its summary.
    public static func gists(_ notes: [Note]) -> [UUID: String] {
        Dictionary(notes.filter { $0.kind == .notetaker }.map { ($0.id, "\($0.name). \(start($0).prefix(gist))") }) { first, _ in first }
    }

    private static func whole(_ note: Note) -> String { "## \(line(note))\n\(start(note))\n\n" }

    /// The summary where there is one, else the start of the transcript.
    private static func start(_ note: Note) -> String { note.summary ?? String(note.text.prefix(withoutSummary)) }

    /// What Share hands over: the title, the summary and the transcript, those there are.
    public static func shared(_ note: Note, voices: Voices) -> String {
        [note.title, note.summary, Transcript.text(note.shownTurns, voices: voices)].compactMap(\.self)
            .filter { !$0.isEmpty }.joined(separator: "\n\n")
    }

    /// How a meeting is named to a model: its title and date.
    public static func line(_ note: Note) -> String {
        "\(note.name), \(note.date.formatted(date: .long, time: .shortened))"
    }
}
