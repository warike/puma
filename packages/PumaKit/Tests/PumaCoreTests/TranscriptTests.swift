import Foundation
import PumaCore
import Testing

/// Words that take 0.3 s each, at the given times.
func words(_ timed: [(String, Double)]) -> [Word] { timed.map { Word($0.0, start: $0.1, end: $0.1 + 0.3) } }

/// Words one after the other, from `start` on.
func said(_ text: String, from start: Double = 0, by speaker: String? = nil) -> [Word] {
    text.split(separator: " ").enumerated().map { Word(String($1), start: start + Double($0) * 0.4, end: start + Double($0) * 0.4 + 0.3, speaker: speaker) }
}

@Suite struct TranscriptTests {
    @Test func aPauseDoesNotCutASentence() {
        let call = words([("We", 0), ("paint", 0.4), ("the", 0.8), ("fence", 3), ("green.", 3.4), ("Agreed?", 5)])
        #expect(Transcript.turns(room: [], call: call) == [Turn(who: "Them", sentences: ["We paint the fence green.", "Agreed?"], unsure: [0, 0])])
    }

    @Test func bothSidesStandInTheOrderTheySpoke() {
        let turns = Transcript.turns(room: said("Shall we start?"), call: said("Yes, I am here.", from: 3))
        #expect(turns.map(\.who) == ["You", "Them"])
    }

    @Test func theMicrophoneAloneHasNoName() {
        #expect(Transcript.turns(room: said("Just me here."), call: []).map(\.who) == [""])
    }

    @Test func aCallFromTheLoudspeakerIsWrittenOnce() {
        let call = said("The numbers look good to me.", from: 1)
        #expect(Transcript.turns(room: call.map { $0.later(by: 0.2) }, call: call).map(\.who) == ["Them"])
    }

    @Test func wordsStillBeingHeardAreCounted() {
        let live = [Word("Hello", start: 0, end: 0.3), Word("there", start: 0.4, end: 0.7, isUnsure: true)]
        #expect(Transcript.turns(room: live, call: []).first?.unsure == [6])
    }

    @Test func theSameSpeakerGoesOnInOneTurn() {
        let first = [Turn(who: "You", sentences: ["One."])], second = [Turn(who: "You", sentences: ["Two."], unsure: [2]), Turn(who: "Them", sentences: ["Three."])]
        let joined = Transcript.join(first, second)
        #expect(joined.map(\.sentences) == [["One.", "Two."], ["Three."]])
        #expect(joined[0].unsure == [0, 2])
    }

    @Test func aSearchCountsEverySentence() {
        let turns = [Turn(who: "You", sentences: ["The budget.", "Nothing."]), Turn(who: "Them", sentences: ["Budget again.", "And the budget."])]
        #expect(Transcript.hits(of: "budget", in: turns) == [0, 1, 1])
        #expect(Transcript.hits(of: "", in: turns).isEmpty)
    }
}

@Suite struct VoiceLabelsTests {
    @Test func twoPeopleOnTheCallAreNumbered() {
        let first = said("I think that is a good plan.", from: 5), second = said("I am not so sure about it.", from: 12)
        let labels = VoiceLabels(room: said("What do you all think of it?"), call: first + second, roomVoices: [VoiceStretch(id: "1", start: 0, end: 4)],
                                 callVoices: [VoiceStretch(id: "a", start: 5, end: 9), VoiceStretch(id: "b", start: 12, end: 16)])
        #expect(Voices.of(Transcript.turns(room: labels.room, call: labels.call)) == ["You", "Speaker 1", "Speaker 2"])
    }

    @Test func theOnlyVoiceOnTheOtherSideIsThem() {
        let labels = VoiceLabels(room: [], call: said("I think that is a good plan."), roomVoices: [], callVoices: [VoiceStretch(id: "a", start: 0, end: 4)])
        #expect(Set(labels.call.compactMap(\.speaker)) == ["Them"])
    }

    @Test func aResumedNoteCountsOn() {
        let labels = VoiceLabels(room: said("One two three four five six."), call: [], roomVoices: [VoiceStretch(id: "a", start: 0, end: 1.1), VoiceStretch(id: "b", start: 1.1, end: 9)], callVoices: [], after: 2)
        #expect(labels.room.allSatisfy { $0.speaker == nil }, "a voice of a few words is no second person")
        let two = said("One two three four five six.") + said("Seven eight nine ten eleven twelve.", from: 10)
        let more = VoiceLabels(room: two, call: [], roomVoices: [VoiceStretch(id: "a", start: 0, end: 4), VoiceStretch(id: "b", start: 10, end: 14)], callVoices: [], after: 2)
        #expect(more.room.compactMap(\.speaker).unique() == ["Speaker 3", "Speaker 4"])
    }
}

@Suite struct SittingTests {
    @Test func resumingMovesTheNewWordsBehindTheOld() {
        let part = { (text: String, seconds: Double) in Sitting.Part(words: said(text), sound: [Int16](repeating: 1, count: Sound.count(seconds))) }
        let first = Sitting(id: .init(), room: part("One.", 2), call: .init(), seconds: 3)
        let all = first.followed(by: Sitting(id: first.id, room: part("Two.", 2), call: .init(), seconds: 2))
        #expect(all.room.words.map(\.start) == [0, 3])
        #expect(all.room.sound.count == Sound.count(5))
        #expect(all.seconds == 5)
    }

    @Test func aGapInTheSoundIsFilledWithSilence() {
        let due = Date()
        #expect(Sound.gap(from: due, to: due + 2) == 2 * Sound.rate)
        #expect(Sound.gap(from: due, to: due + 0.2) == 0)
        #expect(Sound.gap(from: due, to: due - 1) == 0)
    }

    @Test func aNoteIsInTheLanguageSpokenLongest() {
        let changes = [LanguageChange(from: 0, code: "en"), LanguageChange(from: 10, code: "nl"), LanguageChange(from: 80, code: "en")]
        #expect(LanguageChange.longest(of: changes, in: 100) == "nl")
    }
}
