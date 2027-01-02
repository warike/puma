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

    /// Said without a stop, a sentence stands in lines of at most `longestLine` characters, cut at spaces: joined by a
    /// space they are the sentence, and the words that may still change stay at its end.
    @Test func aSentenceWithNoEndIsCutAtSpaces() {
        let heard = said(String(repeating: "we paint the acme fence blue and then ", count: 60) + "order the wood").enumerated().map { $1.marked(unsure: $0 >= 481) }
        let turns = Transcript.turns(room: heard, call: []), lines = Transcript.lines(turns)
        #expect(turns.map(\.sentences.count) == [1] && turns[0].sentences[0].count > 2_000)
        #expect(lines.count > 5 && lines.allSatisfy { $0.text.count <= Transcript.longestLine && !$0.text.hasPrefix(" ") && !$0.text.hasSuffix(" ") })
        #expect(lines.map(\.text).joined(separator: " ") == turns[0].sentences[0])
        #expect(lines.map(\.id) == lines.indices.map { Transcript.Line.Place(turn: 0, line: $0) } && lines.map(\.startsTurn) == [true] + Array(repeating: false, count: lines.count - 1))
        // The last two words, "the wood", may change.
        #expect(lines.map(\.unsure) == Array(repeating: 0, count: lines.count - 1) + [9])
    }

    /// Words that may change over a cut are shared out to both lines; a short sentence is one line, as it was.
    @Test func theWordsThatMayChangeSpanACut() {
        let long = String(repeating: "abcd ", count: 100).dropLast(), turns = [Turn(who: "Them", sentences: ["Short one.", String(long)], unsure: [0, 12])]
        let lines = Transcript.lines(turns)
        #expect(lines.map(\.text.count) == [10, 399, 99])
        #expect(lines.map(\.unsure) == [0, 0, 12])
        let spanning = Transcript.lines([Turn(who: "Them", sentences: [String(long)], unsure: [104])])
        #expect(spanning.map(\.unsure) == [4, 99])
        #expect(Transcript.lines([Turn(who: "", sentences: [String(repeating: "x", count: 900)])]).map(\.text.count) == [900])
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

/// Hears nothing: the voices of a part, without the sound.
private struct Ear: VoiceEar { func hear(_ sound: [Int16]) {} }

@Suite struct SittingTests {
    @Test func resumingMovesTheNewWordsBehindTheOld() {
        let part = { (text: String) in Sitting.Part(words: said(text), voices: [HeardVoices(ear: Ear(), at: 0)]) }
        let first = Sitting(id: .init(), room: part("One."), call: .init(), seconds: 3)
        let all = first.followed(by: Sitting(id: first.id, room: part("Two."), call: .init(), seconds: 2))
        #expect(all.room.words.map(\.start) == [0, 3])
        #expect(all.room.voices.map(\.at) == [0, 3], "what each ear heard is joined where its part began")
        #expect(all.call.voices.isEmpty)
        #expect(all.seconds == 5)
    }

    /// The sound of the first part is long gone (`SoundTape` keeps five minutes), but its ear kept what the models found
    /// in all of it: the windows of both parts are joined, the second where the first ended, and told apart as one, so
    /// a voice from the first minute keeps its name after Resume.
    @Test func aResumedCallTellsApartTheVoicesOfSoundNoLongerKept() {
        let first = 4 * Sound.seconds(SoundTape.kept)
        let call = { (words: [Word]) in Sitting.Part(words: words, voices: [HeardVoices(ear: Ear(), at: 0)]) }
        let before = Sitting(id: .init(), room: .init(), call: call(said("I think that is a good plan.", from: 10) + said("I am not so sure about it.", from: 600)),
                             seconds: first)
        let all = before.followed(by: Sitting(id: before.id, room: .init(), call: call(said("We agreed on it at the start.", from: 5)), seconds: 60))
        #expect(all.call.voices.map(\.at) == [0, first], "the ear of the first part heard all of it, from its start")
        let labelled = all.labelled(room: [], call: [VoiceStretch(id: "a", start: 10, end: 14), VoiceStretch(id: "b", start: 600, end: 604),
                                                     VoiceStretch(id: "a", start: first + 5, end: first + 9)])
        let who = { (at: Double) in labelled.call.words.first { $0.start >= at }?.speaker }
        #expect(who(10) == "Speaker 1")
        #expect(who(600) == "Speaker 2")
        #expect(who(first) == "Speaker 1", "the voice of the first minute, heard again after Resume")
    }

    @Test func aNoteIsInTheLanguageSpokenLongest() {
        let changes = [LanguageChange(from: 0, code: "en"), LanguageChange(from: 10, code: "nl"), LanguageChange(from: 80, code: "en")]
        #expect(LanguageChange.longest(of: changes, in: 100) == "nl")
    }
}
