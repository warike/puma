import PumaCore
import Testing

/// Hears a word in every stretch of loud samples: its text is the language and the sample. Softer sound is a mumble
/// it does not make out, which is what the other language sounds like to it.
private final class ToneReader: StretchReader {
    static let loud: Int16 = 1_000
    private let code: String
    private var at = 0
    private var word: (start: Int, value: Int16)?
    private let pushed: Counter

    init(_ code: String, _ pushed: Counter) { (self.code, self.pushed) = (code, pushed) }

    func push(_ sound: [Int16]) -> [Word] {
        pushed.count += sound.count
        var out: [Word] = []
        for sample in sound {
            if sample >= Self.loud, word == nil { word = (at, sample) }
            if sample < Self.loud, let heard = word {
                out.append(Word("\(code)\(heard.value)", start: Sound.seconds(heard.start), end: Sound.seconds(at)))
                word = nil
            }
            at += 1
        }
        return out
    }

    func finish() -> [Word] { word.map { [Word("\(code)\($0.value)", start: Sound.seconds($0.start), end: Sound.seconds(at))] } ?? [] }
}

private final class Counter { var count = 0 }

/// Opens tone readers, and makes out a mumble as the other chosen language.
private final class ToneLibrary: AccurateReading {
    let pushed = Counter()
    private(set) var holes: [Range<Int>] = []

    func stretch(in code: String) -> (any StretchReader)? { ToneReader(code, pushed) }

    func hole(_ sound: [Int16], at start: Int, not code: String, among chosen: [String]) -> [Word] {
        holes.append(start..<start + sound.count)
        guard let other = chosen.first(where: { $0 != code }) else { return [] }
        return [Word("\(other)-mumble", start: Sound.seconds(start), end: Sound.seconds(start + sound.count))]
    }
}

/// `seconds` of sound: a word of 0.4 s every 0.7 s, each with its own sample, and a mumble of 1.5 s at `mumbles`.
private func sound(seconds: Double, mumbles: [Double] = []) -> [Int16] {
    var out = [Int16](repeating: 0, count: Sound.count(seconds))
    for (index, start) in stride(from: 0.2, to: seconds - 0.5, by: 0.7).enumerated() where !mumbles.contains(where: { abs($0 - start) < 2.5 }) {
        let from = Sound.count(start)
        for at in from..<from + Sound.count(0.4) { out[at] = ToneReader.loud + Int16(index % 500) }
    }
    for start in mumbles {
        for at in Sound.count(start)..<Sound.count(start + 1.5) { out[at] = 800 }
    }
    return out
}

/// Reads it all at the end, as when nothing was read while it recorded.
private func whole(_ sound: [Int16], _ plan: AccuratePlan) -> (words: [Word], library: ToneLibrary) {
    var pass = AccuratePass(), library = ToneLibrary()
    return (pass.finish(SoundTape(sound), plan: plan, using: library), library)
}

/// Gives the pass the sound a tenth of a second at a time, with the plan of each moment, and lets it keep up.
private func rolling(_ sound: [Int16], plans: [(from: Double, plan: AccuratePlan)]) -> (words: [Word], atStop: Int, library: ToneLibrary) {
    var pass = AccuratePass()
    let library = ToneLibrary(), step = Sound.rate / 10
    var tape = SoundTape()
    for end in stride(from: step, through: sound.count, by: step) {
        let plan = plans.last { Sound.count($0.from) <= end }?.plan ?? plans[0].plan
        tape.append(Array(sound[end - step..<end]))
        pass.keepUp(tape, plan: plan, using: library)
    }
    let before = library.pushed.count
    let words = pass.finish(tape, plan: plans[plans.count - 1].plan, using: library)
    return (words, library.pushed.count - before, library)
}

private func plan(_ changes: [(Double, String)], chosen: [String] = ["en"]) -> AccuratePlan {
    AccuratePlan(spoken: changes.map { LanguageChange(from: Sound.count($0.0), code: $0.1) }, chosen: chosen)
}

@Suite struct AccuratePassTests {
    @Test func whatIsReadWhileItRecordsIsWhatTheEndWouldRead() {
        let call = sound(seconds: 180), only = plan([(0, "en")])
        let read = rolling(call, plans: [(0, only)])
        #expect(!read.words.isEmpty)
        #expect(read.words == whole(call, only).words)
        // At the stop only the last of it is left: what it stays behind, and one piece.
        #expect(read.atStop <= AccuratePass.behind + AccuratePass.piece)
    }

    @Test func aShortRecordingIsReadAtTheEnd() {
        let clip = sound(seconds: 20), only = plan([(0, "en")])
        let read = rolling(clip, plans: [(0, only)])
        #expect(read.atStop == clip.count)
        #expect(read.words == whole(clip, only).words)
    }

    @Test func aChangeOfLanguageFoundLaterIsReadFromWhereItBegan() {
        // At 115 s it hears that Dutch began at 89.6 s, in a pause: English had already been read to 100 s.
        let call = sound(seconds: 150), english = plan([(0, "en")]), both = plan([(0, "en"), (89.6, "nl")])
        let read = rolling(call, plans: [(0, english), (115, both)])
        #expect(read.words == whole(call, both).words)
        #expect(read.words.contains { $0.text.hasPrefix("nl") && $0.start >= 89.6 })
        #expect(!read.words.contains { $0.text.hasPrefix("en") && $0.start >= 89.6 })
    }

    @Test func aLanguageThatWasWrongFromTheStartIsReadAgain() {
        let call = sound(seconds: 120), english = plan([(0, "en")]), spanish = plan([(0, "es")])
        let read = rolling(call, plans: [(0, english), (110, spanish)])
        #expect(read.words == whole(call, spanish).words)
    }

    @Test func aFirstLanguageFoundWrongLateIsReadAgainAsFarBackAsTheSoundIsKept() {
        // Heard at 390 s: what was read before the sound it still keeps stays as it was read.
        let call = sound(seconds: 400), english = plan([(0, "en")]), spanish = plan([(0, "es")])
        let read = rolling(call, plans: [(0, english), (390, spanish)])
        let edge = Sound.seconds(SoundTape(Array(call[..<Sound.count(390)])).start)
        let before = whole(Array(call[..<Sound.count(edge + 1)]), english).words.filter { $0.start < edge }
        let after = whole(Array(call[Sound.count(edge)...]), spanish).words.map { $0.later(by: edge) }
        #expect(edge > 0)
        #expect(read.words == before + after)
    }

    /// Heard at 390 s of 400, in three chosen languages, when the sound before 60 s is let go: the words read before it stay as they were read, and
    /// the language it heard last is read from there on.
    private func heardLate(_ changes: [(Double, String)], reading last: String) -> (read: [Word], expected: [Word]) {
        let chosen = ["en", "nl", "es"], call = sound(seconds: 400), english = plan([(0, "en")], chosen: chosen)
        let read = rolling(call, plans: [(0, english), (390, plan(changes, chosen: chosen))])
        let edge = Sound.seconds(SoundTape(Array(call[..<Sound.count(390)])).start)
        let before = whole(Array(call[..<Sound.count(edge + 1)]), english).words.filter { $0.start < edge }
        let after = whole(Array(call[Sound.count(edge)...]), plan([(0, last)], chosen: chosen)).words.map { $0.later(by: edge) }
        return (read.words, before + after)
    }

    @Test func twoChangesThatBeganBeforeTheKeptSoundKeepWhatWasRead() {
        let late = heardLate([(0, "en"), (20, "nl"), (40, "es")], reading: "es")
        #expect(!late.expected.isEmpty)
        #expect(late.read == late.expected)
    }

    @Test func aChangeThatBeganBeforeTheKeptSoundKeepsTheWordsAlreadyRead() {
        let late = heardLate([(0, "en"), (30, "nl")], reading: "nl")
        #expect(late.read.contains { $0.text.hasPrefix("en") && $0.start > 30 && $0.start < 60 })
        #expect(late.read == late.expected)
    }

    @Test func aWrongFirstLanguageAndAnEarlyChangeKeepWhatWasRead() {
        // The live reader only rebuilds a plan of one language; the pass holds without that rule.
        let late = heardLate([(0, "es"), (20, "nl")], reading: "nl")
        #expect(late.read == late.expected)
    }

    @Test func holesInAnotherLanguageAreFilledOnceEach() {
        let call = sound(seconds: 150, mumbles: [30, 70, 140]), both = plan([(0, "en")], chosen: ["en", "nl"])
        let read = rolling(call, plans: [(0, both)]), end = whole(call, both)
        #expect(read.words == end.words)
        #expect(read.words.filter { $0.text == "nl-mumble" }.count == 3)
        #expect(read.library.holes.count == 3, "each hole is asked about once")
        #expect(read.library.holes == end.library.holes)
    }

    @Test func oneLanguageFillsNoHoles() {
        let call = sound(seconds: 90, mumbles: [30]), only = plan([(0, "en")])
        let read = rolling(call, plans: [(0, only)])
        #expect(read.library.holes.isEmpty)
        #expect(read.words == whole(call, only).words)
    }
}
