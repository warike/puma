import Foundation
import PumaCore

/// One recording: live words while sound arrives, then the accurate pass over all of it. `push` and `finish` can be
/// called from any thread; everything they touch is guarded by the engine's `queue`.
final class LiveReader: SpeechReader, @unchecked Sendable {
    private let engine: SpeechEngine
    private let chosen: [String]
    private let onWords: @MainActor ([Word]) -> Void

    private var code: String
    private var session: SpeechSession?
    private var sound: [Int16] = []
    /// When the sound so far ended, by the clock of the source: the next sound is due then.
    private var due: Date
    private var committed: [Word] = []
    private var partial: [Word] = []
    /// What was heard before the last change of language.
    private var kept: [Word] = []
    private var spoken: [LanguageChange]
    /// Another language, heard once: it is a change when heard twice in a row.
    private var maybe: String?
    /// Silence not counted.
    private var sounded = 0
    private var listenAt = 2 * Sound.rate

    /// Where in `sound` the language spoken now began.
    private var begin: Int { spoken.last?.from ?? 0 }

    init(engine: SpeechEngine, listening: Listening, onWords: @escaping @MainActor ([Word]) -> Void) {
        self.engine = engine
        self.onWords = onWords
        chosen = listening.languages
        due = listening.began
        code = chosen.contains(listening.last) ? listening.last : chosen.first ?? listening.last
        spoken = [LanguageChange(from: 0, code: code)]
        engine.queue.async { self.open() }
    }

    /// The library is only ever called on the queue, so the session is let go there too.
    deinit {
        nonisolated(unsafe) let last = session
        session = nil
        engine.queue.async { _ = last }
    }

    func push(_ chunk: [Float], heardAt: Date) {
        engine.queue.async { [self] in
            let gap = Sound.gap(from: due, to: heardAt)
            due = heardAt + Sound.seconds(chunk.count)
            read([Float](repeating: 0, count: gap) + chunk)
        }
    }

    func finish() async -> Heard {
        await withCheckedContinuation { done in engine.queue.async { done.resume(returning: self.reread()) } }
    }

    // MARK: While it is live

    private func open() {
        committed = []
        partial = []
        session = engine.library?.session(code)
    }

    private func read(_ chunk: [Float]) {
        sound += Sound.samples(chunk)
        if chunk.contains(where: { abs($0) > 0.02 }) { sounded += chunk.count }
        // After a change, the new session hears it from where the language began.
        let fresh = followLanguage() ? floats(begin..<sound.count) : chunk
        let events = session?.push(fresh) ?? []
        guard !events.isEmpty else { return }
        events.forEach(take)
        let words = kept + placed(committed + partial)
        DispatchQueue.main.async { [onWords] in onWords(words) }
    }

    private func take(_ event: WireEvent) {
        let words = (event.words ?? []).map(\.word)
        switch event.type {
        case "commit": committed += words; partial = []
        case "replace": committed = words; partial = []
        case "partial": partial = ((event.open ?? []) + (event.tail ?? [])).map { $0.word.marked(unsure: true) }
        default: break
        }
    }

    /// Every second of speech it listens to the last three. Someone who switches is followed from the pause before they did.
    private func followLanguage() -> Bool {
        guard chosen.count > 1, sounded >= listenAt, let library = engine.library else { return false }
        listenAt = sounded + Sound.rate
        let heard = library.listen(floats(max(0, sound.count - 3 * Sound.rate)..<sound.count), chosen: chosen).code
        defer { maybe = heard == code ? nil : heard }
        guard let heard, heard != code, heard == maybe || sounded < 4 * Sound.rate else { return false }
        change(to: heard, from: start(of: heard, library))
        return true
    }

    /// Back from here, pause by pause, for as long as it was already this language.
    private func start(of heard: String, _ library: SpeechLibrary) -> Int {
        let rate = Sound.rate
        var from = sound.count - begin < 4 * rate ? begin : quietest(max(begin, sound.count - 7 * rate)..<sound.count - 2 * rate)
        while from > begin {
            let pause = from - begin < 2 * rate ? begin : quietest(max(begin, from - 5 * rate)..<from - rate)
            guard library.listen(floats(pause..<from), chosen: chosen).code == heard else { break }
            from = pause
        }
        return from
    }

    private func change(to heard: String, from: Int) {
        let time = Sound.seconds(from)
        kept = (kept + placed(committed + partial)).filter { $0.start < time }.map { $0.marked(unsure: false) }
        if from == begin { spoken.removeLast() }
        spoken.append(LanguageChange(from: from, code: heard))
        code = heard
        open()
    }

    private func placed(_ words: [Word]) -> [Word] { words.map { $0.later(by: Sound.seconds(begin)) } }
    private func floats(_ range: Range<Int>) -> [Float] { Sound.floats(sound[range]) }

    /// The middle of the quietest 0.3 s in `range`: a place to cut between words.
    private func quietest(_ range: Range<Int>) -> Int {
        let step = Sound.rate * 3 / 10
        let loud = { (start: Int) in self.sound[start..<start + step].reduce(0) { $0 + abs(Int($1)) } }
        let starts = stride(from: range.lowerBound, to: range.upperBound - step, by: step / 3)
        return (starts.min { loud($0) < loud($1) } ?? range.lowerBound) + step / 2
    }

    // MARK: When it ends

    private func reread() -> Heard {
        guard let library = engine.library else { return Heard(words: [], sound: sound, language: code) }
        var other: String?
        if spoken.count == 1 {
            // In one language as far as it could tell. A short clip never reached the first check, so here it listens
            // to all of it. Clearly one that is not chosen: read as a wrong one it comes out empty, so it is written
            // down in that language anyway.
            let heard = library.listen(floats(0..<min(sound.count, 60 * Sound.rate)), chosen: chosen)
            other = heard.other
            spoken = [LanguageChange(from: 0, code: heard.other ?? heard.code ?? code)]
        }
        let words = library.transcribe(sound, spoken: spoken, chosen: other.map { [$0] } ?? chosen)
        return Heard(words: words, sound: sound, language: LanguageChange.longest(of: spoken, in: sound.count) ?? code, otherLanguage: other)
    }
}
