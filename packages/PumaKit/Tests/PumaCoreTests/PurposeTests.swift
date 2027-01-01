import PumaCore
import Testing

/// Counts which reading the end asked for: the live session to its end, or the accurate pass.
private final class Ending {
    var finishedLive = 0
    var readAgain = 0
    /// What the live session heard while it recorded, and the word of the sentence still open that only its end gives.
    let heard = [Word("Pack", start: 0.2, end: 0.5), Word("the", start: 0.6, end: 0.7).marked(unsure: true)]
    let tail = Word("bags", start: 0.8, end: 1.1)
    let accurate = [Word("Accurate", start: 0.2, end: 1.1)]

    func words(_ purpose: Purpose, readIn code: String, plan: AccuratePlan, other: String? = nil) -> [Word] {
        purpose.finalWords(readIn: code, plan: plan, other: other, finishLive: {
            self.finishedLive += 1
            return self.heard + [self.tail.marked(unsure: true)]
        }, accurate: {
            self.readAgain += 1
            return self.accurate
        })
    }
}

private func plan(_ codes: [String], chosen: [String] = ["en", "nl"]) -> AccuratePlan {
    AccuratePlan(spoken: codes.enumerated().map { LanguageChange(from: $0 * Sound.rate, code: $1) }, chosen: chosen)
}

@Suite struct PurposeTests {
    @Test func aDictationInOneLanguageEndsWithItsLiveWordsAndTheTailItsSessionFlushes() {
        let ending = Ending()
        let words = ending.words(.dictation, readIn: "en", plan: plan(["en"]))
        #expect(words.map(\.text) == ["Pack", "the", "bags"])
        #expect(words.allSatisfy { !$0.isUnsure })
        #expect(ending.finishedLive == 1)
        #expect(ending.readAgain == 0)
    }

    @Test func aCallIsAlwaysReadAgainForItsNote() {
        let ending = Ending()
        #expect(ending.words(.call, readIn: "en", plan: plan(["en"])) == ending.accurate)
        #expect(!Purpose.call.keepsLiveWords(readIn: "en", plan: plan(["en"]), other: nil))
        #expect(ending.finishedLive == 0)
    }

    @Test func aDictationWhoseFirstMinuteSoundsLikeAnotherLanguageIsReadAgain() {
        let ending = Ending()
        #expect(ending.words(.dictation, readIn: "en", plan: plan(["nl"])) == ending.accurate)
        #expect(ending.words(.dictation, readIn: "nl", plan: plan(["en", "nl"])) == ending.accurate)
        #expect(ending.finishedLive == 0)
    }

    @Test func aDictationInALanguageOutsideTheChosenIsReadAgain() {
        let ending = Ending()
        #expect(ending.words(.dictation, readIn: "en", plan: plan(["en"], chosen: ["en"]), other: "nl") == ending.accurate)
        #expect(ending.finishedLive == 0)
    }
}
