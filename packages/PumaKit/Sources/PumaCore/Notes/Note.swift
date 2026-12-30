import Foundation

/// A dictation or a meeting, as it is kept on disk.
public struct Note: Codable, Identifiable, Hashable, Sendable {
    public enum Kind: String, Codable, Sendable { case dictation, notetaker }

    public var id = UUID()
    public var kind: Kind
    public var date = Date()
    public var seconds: Double = 0
    public var lang = ""
    public var text = ""
    /// Who said what.
    public var turns: [Turn]?
    public var title: String?
    /// What the person wrote themselves.
    public var thoughts: String?
    public var summary: String?
    /// "Speaker 1" is Anna.
    public var names: [String: String]?
    /// Who was invited, from the calendar.
    public var guests: [String]?

    public init(kind: Kind, date: Date = Date()) {
        self.kind = kind
        self.date = date
    }

    public var name: String { title.flatMap { $0.isEmpty ? nil : $0 } ?? "Untitled" }

    /// Nothing worth keeping: no words, and no title but the calendar's.
    public var isEmpty: Bool { text.isEmpty && (thoughts ?? "").isEmpty && ((title ?? "").isEmpty || guests != nil) }

    /// So little was said that it may have been started by mistake.
    public var isShort: Bool { wordCount < 8 && (thoughts ?? "").isEmpty }

    public var wordCount: Int { text.split(whereSeparator: \.isWhitespace).count }

    /// Notes from before turns were kept have only their text.
    public var shownTurns: [Turn] {
        turns ?? (text.isEmpty ? [] : [Turn(who: "", sentences: text.components(separatedBy: "\n\n"))])
    }

    /// The conversation, and the text made of it.
    public mutating func write(_ turns: [Turn]) {
        self.turns = turns
        text = Transcript.text(turns, voices: Voices(names: names))
    }

    public func contains(_ search: String) -> Bool {
        search.isEmpty || [title, text, summary, thoughts].contains { $0?.localizedCaseInsensitiveContains(search) == true }
    }
}

/// The notes of one day.
public struct NoteDay: Identifiable, Sendable, Equatable {
    public let day: Date
    public var notes: [Note]
    public var id: Date { day }

    /// Notes that are in order stay in order.
    public static func group(_ notes: [Note], in calendar: Calendar = .current) -> [NoteDay] {
        notes.reduce(into: []) { days, note in
            let day = calendar.startOfDay(for: note.date)
            if days.last?.day == day { days[days.count - 1].notes.append(note) } else { days.append(NoteDay(day: day, notes: [note])) }
        }
    }

    /// Days in a row with a note, up to today. A day that has only just begun does not break it.
    public static func streak(_ notes: [Note], today: Date = Date(), in calendar: Calendar = .current) -> Int {
        let days = Set(notes.map { calendar.startOfDay(for: $0.date) })
        let start = calendar.startOfDay(for: today)
        let before = { (day: Date) in calendar.date(byAdding: .day, value: -1, to: day) ?? .distantPast }
        var day = days.contains(start) ? start : before(start), count = 0
        while days.contains(day) {
            count += 1
            day = before(day)
        }
        return count
    }
}
