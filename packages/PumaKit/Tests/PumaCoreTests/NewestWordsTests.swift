import PumaCore
import Testing

/// What stands on a screen as it is heard: the newest words only, never the whole of a long meeting.
@Suite struct NewestWordsTests {
    @Test func aLongMeetingShowsOnlyItsNewestWords() {
        let words = (0..<5_000).map { Word("w\($0)", start: Double($0), end: Double($0) + 0.5) }
        let shown = Word.newest(words)
        #expect(shown.split(separator: " ").count == Word.onScreen)
        #expect(shown.hasSuffix("w4999") && !shown.contains("w4919 "), "the newest, from the last word back")
    }

    @Test func aFewWordsShowWhole() {
        let words = [Word("Pack", start: 0, end: 0.3), Word("the", start: 0.4, end: 0.5), Word("bags", start: 0.6, end: 0.9), Word(".", start: 0.9, end: 0.9, joinsPrevious: true)]
        #expect(Word.newest(words) == "Pack the bags.")
    }
}
