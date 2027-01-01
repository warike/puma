import Foundation

/// Reads one stretch of a recording in one language, a piece at a time. Made by the speech library.
public protocol StretchReader: AnyObject {
    /// The next piece of the stretch. Gives the words that are ready, timed from where the stretch begins.
    func push(_ sound: [Int16]) -> [Word]
    /// The words that were still open.
    func finish() -> [Word]
}

/// The speech library, as the accurate pass uses it.
public protocol AccurateReading: AnyObject {
    func stretch(in code: String) -> (any StretchReader)?
    /// Sound in which `code` heard no words, from sample `start`: what it says, when it is another of `chosen`; else
    /// nothing.
    func hole(_ sound: [Int16], at start: Int, not code: String, among chosen: [String]) -> [Word]
}

/// How a recording is read: where each language began, and the languages chosen.
public struct AccuratePlan: Sendable, Equatable {
    public let spoken: [LanguageChange]
    public let chosen: [String]

    public init(spoken: [LanguageChange], chosen: [String]) {
        self.spoken = spoken
        self.chosen = chosen
    }
}

/// The accurate pass: each stretch of a recording in its own language, from where it begins, five seconds at a time.
/// It keeps up while the sound comes in, `behind` the newest of it, so that at the stop only the last of it is left;
/// the words come out as if it had all been read at the end. When the plan changes, as when a change of language is
/// heard, it reads again from where the plan changed, as far back as the sound is kept (`SoundTape.kept`); what it
/// read before that stays as it was read.
public struct AccuratePass {
    public static let piece = 5 * Sound.rate
    /// Most changes of language are heard before it reads that far.
    public static let behind = 15 * Sound.rate
    /// Nothing is read in the first minute: a recording heard in one language is read in the language of its first.
    public static let first = 60 * Sound.rate

    private struct Stretch {
        let from: Int
        let code: String
        let reader: (any StretchReader)?
        /// Where its reader began: `from`, or the first sound still kept when it was read again.
        let began: Int
        /// Where it has read to.
        var read: Int
        var words: [Word] = []
        /// How many of `words` were looked at for holes, and where the next hole would begin.
        var looked = 0
        var holeFrom: Int
    }

    private struct Read {
        let from: Int
        let code: String
        let end: Int
        let words: [Word]
    }

    private struct Hole: Hashable {
        let code: String
        let range: Range<Int>
    }

    private var done: [Read] = []
    /// Words read before the sound that is still kept, of stretches the plan read again: they stay.
    private var settled: [Word] = []
    /// Where the settled words end: nothing before it is read again.
    private var settledTo = 0
    private var open: Stretch?
    private var plan = AccuratePlan(spoken: [], chosen: [])
    /// What each hole said, asked once.
    private var holes: [Hole: [Word]] = [:]

    public init() {}

    /// Reads at most one piece, if there is one far enough behind the newest sound.
    public mutating func keepUp(_ sound: SoundTape, plan: AccuratePlan, using library: some AccurateReading) {
        guard sound.count >= Self.first else { return }
        follow(plan, sound, library)
        step(sound, upTo: sound.count - Self.behind, library)
    }

    /// Reads what is left, and gives all the words.
    public mutating func finish(_ sound: SoundTape, plan: AccuratePlan, using library: some AccurateReading) -> [Word] {
        follow(plan, sound, library)
        while step(sound, upTo: sound.count, library) {}
        if let last = open { close(last, at: sound.count, sound, library) }
        open = nil
        let words = done.flatMap(\.words)
        return settled.isEmpty ? words : (settled + words).sorted { $0.start < $1.start }
    }

    // MARK: Following the plan

    /// Keeps what the plan still has, and opens the stretch it reads next.
    private mutating func follow(_ next: AccuratePlan, _ sound: SoundTape, _ library: some AccurateReading) {
        if next.chosen != plan.chosen {
            letGo(0, sound, library)
            holes = [:]
        }
        plan = next
        let spoken = next.spoken
        guard !spoken.isEmpty else { return }
        var kept = 0
        while kept < done.count, kept + 1 < spoken.count, done[kept].from == spoken[kept].from, done[kept].code == spoken[kept].code,
              done[kept].end == spoken[kept + 1].from { kept += 1 }
        if kept < done.count { letGo(kept, sound, library) }
        let wanted = spoken[done.count]
        if let stretch = open, stretch.from != wanted.from || stretch.code != wanted.code || stretch.read < sound.start {
            letGo(done.count, sound, library)
        }
        if open == nil {
            let began = max(wanted.from, sound.start)
            open = Stretch(from: wanted.from, code: wanted.code, reader: library.stretch(in: wanted.code), began: began, read: began, holeFrom: began)
        }
    }

    /// Lets go of what is read again, from the stretch at `index` on. Of it, the words before the sound still kept stay
    /// as they were read: there is nothing left to read them again from.
    private mutating func letGo(_ index: Int, _ sound: SoundTape, _ library: some AccurateReading) {
        var words = done[index...].flatMap(\.words)
        if let stretch = open {
            let upTo = min(stretch.read, sound.start)
            let many = plan.chosen.count > 1 && upTo > stretch.began
            words += many ? filled(stretch.words, stretch.began..<upTo, stretch.code, sound, library) : stretch.words
        }
        done.removeSubrange(index...)
        open = nil
        guard sound.start > settledTo else { return }
        settled += words.filter { (settledTo..<sound.start).contains(Sound.count($0.start)) }
        settledTo = sound.start
    }

    /// Where the stretch being read ends, when the plan knows.
    private var end: Int? { done.count + 1 < plan.spoken.count ? plan.spoken[done.count + 1].from : nil }

    // MARK: Reading

    /// One piece, or the end of a stretch; false when there was nothing to do before `limit`.
    @discardableResult
    private mutating func step(_ sound: SoundTape, upTo limit: Int, _ library: some AccurateReading) -> Bool {
        guard let read = open?.read else { return false }
        let to: Int
        if let end {
            if read >= end, let stretch = open.take() {
                close(stretch, at: end, sound, library)
                follow(plan, sound, library)
                return true
            }
            to = min(read + Self.piece, end)
        } else {
            guard limit == sound.count ? read < limit : read + Self.piece <= limit else { return false }
            to = min(read + Self.piece, limit)
        }
        // Taken out while it grows, so that its words are not copied.
        guard var stretch = open.take() else { return false }
        self.read(&stretch, to: to, sound, library)
        open = stretch
        return true
    }

    private mutating func read(_ stretch: inout Stretch, to end: Int, _ sound: SoundTape, _ library: some AccurateReading) {
        let offset = Sound.seconds(stretch.began)
        stretch.words += (stretch.reader?.push(sound[stretch.read..<end]) ?? []).map { $0.later(by: offset) }
        stretch.read = end
        guard plan.chosen.count > 1 else { return }
        // The holes before the words that are in: the same ones the end will look at.
        for word in stretch.words[stretch.looked...] {
            let start = Sound.count(word.start)
            if start - stretch.holeFrom > Sound.rate { _ = hole(sound, stretch.holeFrom..<start, stretch.code, library) }
            stretch.holeFrom = max(stretch.holeFrom, Sound.count(word.end))
        }
        stretch.looked = stretch.words.count
    }

    /// The rest of its words. Read past its end, as when the change was heard late, it keeps only those before it, and
    /// those before the sound still kept: the next stretch cannot read them again, so they stay as they were read.
    /// A stretch let go before it began keeps nothing.
    private mutating func close(_ stretch: Stretch, at end: Int, _ sound: SoundTape, _ library: some AccurateReading) {
        let offset = Sound.seconds(stretch.began)
        var words = stretch.words + (stretch.reader?.finish() ?? []).map { $0.later(by: offset) }
        let late = stretch.read > end ? min(stretch.read, sound.start) : end
        // It never ends before it begins.
        let upTo = max(stretch.began, end, late)
        if stretch.read > end { words = words.filter { Sound.count($0.start) < upTo } }
        if plan.chosen.count > 1 { words = filled(words, stretch.began..<upTo, stretch.code, sound, library) }
        done.append(Read(from: stretch.from, code: stretch.code, end: end, words: words))
    }

    // MARK: Holes

    /// Someone who says a few sentences in another language comes out as nothing at all. So where there is sound and
    /// there are no words, it listens again in the language of just that part.
    private mutating func filled(_ words: [Word], _ part: Range<Int>, _ code: String, _ sound: SoundTape, _ library: some AccurateReading) -> [Word] {
        Self.filled(words, part) { hole(sound, $0, code, library) }
    }

    /// The words of `part`, with what `hole` hears in each gap of a second or more between them where there is sound.
    public static func filled(_ words: [Word], _ part: Range<Int>, hole: (Range<Int>) -> [Word]) -> [Word] {
        var out = words, from = part.lowerBound
        let spans = words.map { (Sound.count($0.start), Sound.count($0.end)) } + [(part.upperBound, part.upperBound)]
        for (start, end) in spans {
            defer { from = max(from, min(end, part.upperBound)) }
            guard start - from > Sound.rate, start <= part.upperBound else { continue }
            out += hole(from..<start)
        }
        return out.count == words.count ? words : out.sorted { $0.start < $1.start }
    }

    /// Asked once; a hole that began before the sound still kept is asked about what is kept of it.
    private mutating func hole(_ sound: SoundTape, _ range: Range<Int>, _ code: String, _ library: some AccurateReading) -> [Word] {
        let key = Hole(code: code, range: range)
        if let known = holes[key] { return known }
        let kept = sound.kept(range), part = sound[kept]
        let heard = Self.sounds(part[...]) ? library.hole(part, at: kept.lowerBound, not: code, among: plan.chosen) : []
        holes[key] = heard
        return heard
    }

    /// More than an eighth of a second of it is not silence.
    public static func sounds(_ part: ArraySlice<Int16>) -> Bool { part.lazy.filter { abs(Int($0)) > 650 }.count > Sound.rate / 8 }
}
