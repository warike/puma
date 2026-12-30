import Foundation

/// What a model gets to read of the person's meetings.
public enum Material {
    /// As much as fits: a model reads no more than this many letters at once.
    private static let limit = 150_000
    private static let withoutSummary = 4_000

    /// Where the transcript begins, after what is known of the meeting.
    public static let transcriptMark = "Transcript ("

    public static func meeting(_ note: Note, turns: [Turn]? = nil, me: String) -> String {
        let voices = Voices(names: note.names, me: me), said = turns ?? note.turns ?? []
        let transcript = said.isEmpty ? note.text : Transcript.text(said, voices: voices)
        return [
            "Meeting: \(heading(note))",
            note.guests.flatMap { $0.isEmpty ? nil : "Invited: \($0.joined(separator: ", "))" },
            note.thoughts.flatMap { $0.isEmpty ? nil : "The person's own notes:\n\($0)" },
            "\(transcriptMark)\"\(voices.plain(Side.room.rawValue))\" is the person you write for):\n\(transcript)",
        ].compactMap(\.self).joined(separator: "\n\n")
    }

    /// The newest meetings first: the summary where there is one, else the start of the transcript.
    public static func allMeetings(_ notes: [Note], today: Date = Date()) -> String {
        var out = "", meetings = notes.filter { $0.kind == .notetaker }[...]
        while let note = meetings.first {
            let one = "## \(heading(note))\n\(note.summary ?? String(note.text.prefix(withoutSummary)))\n\n"
            if out.count + one.count > limit { break }
            out += one
            meetings = meetings.dropFirst()
        }
        if !meetings.isEmpty { out += meetings.count == 1 ? "1 older meeting is left out: it does not fit." : "\(meetings.count) older meetings are left out: they do not fit." }
        let day = today.formatted(date: .complete, time: .omitted)
        return "Today is \(day).\n\n" + (out.isEmpty ? "There are no meetings yet." : out)
    }

    /// What Share hands over: the title, the summary and the transcript, those there are.
    public static func shared(_ note: Note, voices: Voices) -> String {
        [note.title, note.summary, Transcript.text(note.shownTurns, voices: voices)].compactMap(\.self)
            .filter { !$0.isEmpty }.joined(separator: "\n\n")
    }

    private static func heading(_ note: Note) -> String {
        "\(note.name), \(note.date.formatted(date: .long, time: .shortened))"
    }
}
