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

    /// The title, or else the first words of what was said: what the phone's list and page show. A note with neither is
    /// "New note" there; the Mac's `name` for it stays "Untitled".
    public var shortTitle: String {
        if let title, !title.isEmpty { return title }
        let words = text.split(whereSeparator: \.isWhitespace), first = words.prefix(Self.shortTitleWords).joined(separator: " ")
        if first.isEmpty { return "New note" }
        return words.count > Self.shortTitleWords ? first + "…" : first
    }

    /// How many words of a note without a title head it.
    static let shortTitleWords = 8

    /// Nothing worth keeping: no words, and no title but the calendar's.
    public var isEmpty: Bool { text.isEmpty && (thoughts ?? "").isEmpty && ((title ?? "").isEmpty || guests != nil) }

    /// So little was said that it may have been started by mistake.
    public var isShort: Bool { wordCount < 8 && (thoughts ?? "").isEmpty }

    public var wordCount: Int { text.split(whereSeparator: \.isWhitespace).count }

    /// Fewer words than this are not worth a summary or an answer: a writer would make up the rest.
    public static let fewestWordsToRead = 20

    /// Enough for a writer: so many words said, or typed under My thoughts.
    public var hasSomethingToRead: Bool { Self.hasSomethingToRead(said: shownTurns, thoughts: thoughts) }

    /// The same, while the turns are still being said. Counts no further than it needs to.
    public static func hasSomethingToRead(said turns: [Turn], thoughts: String?) -> Bool {
        func reaches(_ texts: some Sequence<String>) -> Bool {
            var count = 0
            for text in texts {
                count += text.split(whereSeparator: \.isWhitespace).count
                if count >= fewestWordsToRead { return true }
            }
            return false
        }
        return reaches(turns.lazy.flatMap(\.sentences)) || reaches([thoughts ?? ""])
    }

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
