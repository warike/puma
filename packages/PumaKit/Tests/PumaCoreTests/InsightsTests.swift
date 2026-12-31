import Foundation
import PumaCore
import Testing

@Suite struct InsightsTests {
    private let calendar = Calendar(identifier: .gregorian)
    /// Noon, so that a day ago is always yesterday.
    private var today: Date { calendar.date(from: DateComponents(year: 2026, month: 5, day: 20, hour: 12)) ?? Date() }

    private func note(_ kind: Note.Kind, daysAgo: Int, words: Int = 0, seconds: Double = 0) -> Note {
        var note = Note(kind: kind, date: today.addingTimeInterval(Double(-daysAgo) * 86_400))
        note.text = Array(repeating: "word", count: words).joined(separator: " ")
        note.seconds = seconds
        return note
    }

    private func insights(_ notes: [Note]) -> Insights { Insights(notes, today: today, in: calendar) }

    @Test func anEmptyLibraryHasNothingToCount() {
        let empty = insights([])
        #expect(empty.streak == 0 && empty.longest == 0 && empty.words == 0 && empty.notes == 0)
        #expect(empty.dictatedWords == 0 && empty.notetakerNotes == 0 && empty.notetakerSeconds == 0)
        #expect(empty.wordsPerMinute == nil)
        #expect(empty.days.count == Insights.weeks * 7 && empty.days.allSatisfy { $0.level == 0 })
        #expect(empty.notetakerTime == Insights.Time(amount: 0, isHours: false))
    }

    @Test func theStreakIsTheOneOfTheNotesAndTheLongestIsKept() {
        let notes = [0, 1, 2, 5, 6, 7, 8, 9, 20].map { note(.dictation, daysAgo: $0) }
        let counted = insights(notes)
        #expect(counted.streak == NoteDay.streak(notes, today: today, in: calendar))
        #expect(counted.streak == 3 && counted.longest == 5)
    }

    @Test func aStreakThatEndedYesterdayStillCounts() {
        let counted = insights([note(.notetaker, daysAgo: 1), note(.dictation, daysAgo: 2), note(.dictation, daysAgo: 2)])
        #expect(counted.streak == 2 && counted.longest == 2)
        #expect(insights([note(.dictation, daysAgo: 2)]).streak == 0)
        #expect(insights([note(.dictation, daysAgo: 2)]).longest == 1)
    }

    @Test func theDaysEndTodayAndGetDarkerWithMoreNotes() {
        let notes = [0, 0, 0, 0, 1, 1, 1, 2].map { note(.dictation, daysAgo: $0) } + [note(.notetaker, daysAgo: 200)]
        let days = insights(notes).days
        #expect(days.last?.day == calendar.startOfDay(for: today))
        #expect(days.first?.day == calendar.date(byAdding: .day, value: -(Insights.weeks * 7 - 1), to: calendar.startOfDay(for: today)))
        #expect(days.suffix(3).map(\.level) == [1, 2, 3])
        #expect(days.dropLast(3).allSatisfy { $0.level == 0 })
    }

    @Test func wordsAndNotesAreCountedByKind() {
        let counted = insights([note(.dictation, daysAgo: 0, words: 30), note(.notetaker, daysAgo: 0, words: 500, seconds: 1_800),
                                note(.notetaker, daysAgo: 3, words: 100, seconds: 5_400)])
        #expect(counted.words == 630 && counted.notes == 3)
        #expect(counted.dictatedWords == 30 && counted.notetakerNotes == 2 && counted.notetakerSeconds == 7_200)
        #expect(counted.notetakerTime == Insights.Time(amount: 2, isHours: true))
    }

    @Test func lessThanAnHourIsSaidInMinutes() {
        #expect(insights([note(.notetaker, daysAgo: 0, seconds: 1_500)]).notetakerTime == Insights.Time(amount: 25, isHours: false))
        #expect(insights([note(.notetaker, daysAgo: 0, seconds: 5_000)]).notetakerTime == Insights.Time(amount: 1, isHours: true))
    }

    @Test func theSpeedComesOnlyFromDictationsThatWereTimed() {
        let timed = [note(.dictation, daysAgo: 0, words: 60, seconds: 30), note(.dictation, daysAgo: 1, words: 30, seconds: 30)]
        let untimed = [note(.dictation, daysAgo: 0, words: 999), note(.notetaker, daysAgo: 0, words: 50, seconds: 10)]
        #expect(insights(timed + untimed).wordsPerMinute == 90)
        #expect(insights(untimed).wordsPerMinute == nil)
    }

    /// A damaged note that says it took almost no time does not stop the app.
    @Test func aDictationOfNoTimeAtAllDoesNotBreakTheSpeed() {
        #expect(insights([note(.dictation, daysAgo: 0, words: 1, seconds: 1e-18)]).wordsPerMinute == Insights.fastest * 10)
        #expect(insights([note(.notetaker, daysAgo: 0, seconds: .infinity)]).notetakerTime == Insights.Time(amount: 0, isHours: false))
        #expect(insights([note(.notetaker, daysAgo: 0, seconds: 1e300)]).notetakerTime == Insights.Time(amount: 876_000, isHours: true))
        let hour = note(.notetaker, daysAgo: 0, seconds: 3_600)
        #expect(insights([hour, note(.notetaker, daysAgo: 0, seconds: -3_600)]).notetakerTime == Insights.Time(amount: 1, isHours: true))
        #expect(insights([hour, note(.notetaker, daysAgo: 0, seconds: .nan)]).notetakerTime == Insights.Time(amount: 1, isHours: true))
        let timed = note(.dictation, daysAgo: 0, words: 60, seconds: 30)
        #expect(insights([timed, note(.dictation, daysAgo: 0, words: 5, seconds: .infinity)]).wordsPerMinute == 120)
    }

    @Test func theSpeedIsComparedWithTypingOnly() {
        #expect(Insights.typing == 40)
        #expect(Insights.comparedWithTyping(121) == "3× as fast as typing")
        #expect(Insights.comparedWithTyping(79) == "2× as fast as typing")
        #expect(Insights.comparedWithTyping(50) == "About as fast as typing")
        #expect(Insights.comparedWithTyping(20) == "Slower than typing, so far")
    }

    @Test func theWordsAreComparedWithThingsPeopleRead() {
        #expect(Insights.likeness(of: 0) == nil)
        #expect(Insights.likeness(of: 300) == "About as long as a letter.")
        #expect(Insights.likeness(of: 5_000) == "About as long as a short story.")
        #expect(Insights.likeness(of: 20_000) == "About as long as a novella.")
        #expect(Insights.likeness(of: 48_210) == "About as long as a short novel.")
        #expect(Insights.likeness(of: 120_000) == "As long as a novel, and more.")
    }
}
