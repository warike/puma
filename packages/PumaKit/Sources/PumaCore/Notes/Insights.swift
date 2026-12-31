import Foundation

/// What the notes add up to, worked out from them each time: nothing of it is stored. It compares the person only with
/// themselves, and with typing.
public struct Insights: Equatable, Sendable {
    /// One day of the grid, and how busy it was: 0 for no note, up to 3.
    public struct Day: Equatable, Sendable {
        public let day: Date
        public let level: Int
    }

    /// A length of time in the unit it is best said in.
    public struct Time: Equatable, Sendable {
        public let amount: Int
        public let isHours: Bool

        public init(amount: Int, isHours: Bool) {
            self.amount = amount
            self.isHours = isHours
        }
    }

    /// How many weeks of days the grid shows, the last ending today.
    public static let weeks = 15
    /// Words a minute most people type.
    public static let typing = 40
    /// Words a minute that fill the gauge of speed: fast speech.
    public static let fastest = 180

    /// Days in a row with a note, as `NoteDay.streak` counts them.
    public let streak: Int
    /// The most days in a row there ever were.
    public let longest: Int
    /// The last `weeks` weeks, oldest first.
    public let days: [Day]
    /// The words of every note, and how many notes there are.
    public let words: Int
    public let notes: Int
    public let dictatedWords: Int
    public let notetakerNotes: Int
    public let notetakerSeconds: Double
    /// From the dictations that know how long they took; nil while none does.
    public let wordsPerMinute: Int?

    public init(_ notes: [Note], today: Date = Date(), in calendar: Calendar = .current) {
        let dictations = notes.filter { $0.kind == .dictation }, meetings = notes.filter { $0.kind == .notetaker }
        let perDay = Dictionary(grouping: notes) { calendar.startOfDay(for: $0.date) }.mapValues(\.count)
        let start = calendar.startOfDay(for: today)
        streak = NoteDay.streak(notes, today: today, in: calendar)
        longest = Self.longest(Set(perDay.keys), in: calendar)
        days = (0..<Self.weeks * 7).reversed().compactMap { ago in
            calendar.date(byAdding: .day, value: -ago, to: start).map { Day(day: $0, level: Self.level(perDay[$0] ?? 0)) }
        }
        words = notes.reduce(0) { $0 + $1.wordCount }
        self.notes = notes.count
        dictatedWords = dictations.reduce(0) { $0 + $1.wordCount }
        notetakerNotes = meetings.count
        notetakerSeconds = meetings.reduce(0) { $0 + Self.length($1) }
        let timed = dictations.filter { Self.length($0) > 0 }, seconds = timed.reduce(0) { $0 + $1.seconds }
        // No one speaks ten times faster than fast speech: a note that says so took almost no time, and is held to that.
        let rate = Double(timed.reduce(0) { $0 + $1.wordCount }) / seconds * 60
        wordsPerMinute = timed.isEmpty ? nil : Int(min(rate, Double(Self.fastest * 10)).rounded())
    }

    /// An hour or more in whole hours, less in whole minutes.
    public var notetakerTime: Time {
        // A damaged note may say anything; a hundred years is more than anyone records.
        let seconds = notetakerSeconds.isFinite ? min(max(notetakerSeconds, 0), 100 * 365 * 86_400) : 0
        return seconds >= 3_600 ? Time(amount: Int(seconds / 3_600), isHours: true) : Time(amount: Int(seconds / 60), isHours: false)
    }

    /// A speed beside typing's usual one: never beside another person.
    public static func comparedWithTyping(_ wordsPerMinute: Int) -> String {
        let times = Double(wordsPerMinute) / Double(typing)
        return switch times {
        case ..<0.8: "Slower than typing, so far"
        case ..<1.5: "About as fast as typing"
        default: "\(Int(times.rounded()))× as fast as typing"
        }
    }

    /// Something to read that is about as long; nil for no words.
    public static func likeness(of words: Int) -> String? {
        switch words {
        case 0: nil
        case ..<1_000: "About as long as a letter."
        case ..<7_500: "About as long as a short story."
        case ..<40_000: "About as long as a novella."
        case ..<90_000: "About as long as a short novel."
        default: "As long as a novel, and more."
        }
    }

    /// How long a note took; nothing for a damaged one that says less than nothing or forever.
    private static func length(_ note: Note) -> Double { note.seconds.isFinite && note.seconds > 0 ? note.seconds : 0 }

    /// One note is a quiet day, two or three a busy one, four or more the busiest.
    private static func level(_ notes: Int) -> Int { min(notes, 4) == 4 ? 3 : min(notes, 2) }

    private static func longest(_ days: Set<Date>, in calendar: Calendar) -> Int {
        days.reduce(0) { best, day in
            // Count only from the first day of a run.
            guard let before = calendar.date(byAdding: .day, value: -1, to: day), !days.contains(before) else { return best }
            var count = 1, next = day
            while let after = calendar.date(byAdding: .day, value: 1, to: next), days.contains(after) {
                count += 1
                next = after
            }
            return max(best, count)
        }
    }
}
