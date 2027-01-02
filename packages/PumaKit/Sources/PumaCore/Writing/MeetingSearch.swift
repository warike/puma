import Foundation

/// Finds the meetings a question is about, and the passages in them that answer it: BM25 over the title, the guests, the
/// summary and the transcript. A word counts by its first five letters, without case or accents, so "invoices" finds
/// "invoicing". Made for one question and thrown away: it keeps nothing.
public struct MeetingSearch: Sendable {
    private static let stem = 5, k1 = 1.2, b = 0.75
    /// About a breath of speech: long turns are cut into passages of at most this many words.
    private static let passageWords = 60
    /// A passage that scores less than this share of the best one matches only common words, such as "the".
    private static let closeEnough = 0.4
    /// Of the meetings sent, how many are chosen by meaning when there is any.
    private static let byMeaning = 5

    /// Each word of the question once.
    private let keys: [UInt64]

    public init(_ question: String) {
        var keys: [UInt64] = []
        Self.scan(question) { key, _ in if !keys.contains(key) { keys.append(key) } }
        self.keys = keys
    }

    /// The words of a text as the search counts them.
    public static func terms(_ text: String) -> [String] {
        var out: [String] = []
        scan(text, folded: { out.append($0) }) { _, _ in }
        return out
    }

    /// Every note, the best match first. Notes that match equally keep their order, so a question that matches nothing
    /// gets them as they came: the newest first.
    public func ranked(_ notes: [Note]) -> [Note] {
        guard !keys.isEmpty else { return notes }
        return Self.order(scores(notes)).map { notes[$0] }
    }

    /// A note the search found, and the words around where the question's word was said.
    public struct Found: Sendable {
        public let note: Note
        public let glimpse: String?
    }

    /// Only the notes that have a word of the question, the best match first, each with its glimpse: what the phone's
    /// search lists. A question of no words finds nothing. The glimpse comes from the same reading as the score. A search
    /// whose task is cancelled, as when newer words replace it, stops between notes and finds nothing.
    public func found(_ notes: [Note]) -> [Found] {
        guard !keys.isEmpty else { return [] }
        var counted: [Counted] = []
        counted.reserveCapacity(notes.count)
        for note in notes {
            if Task.isCancelled { return [] }
            counted.append(count(note))
        }
        let scores = Self.bm25(counted, keys: keys.count)
        return Self.order(scores).filter { scores[$0] > 0 }.map { Found(note: notes[$0], glimpse: glimpse(notes[$0], counted[$0])) }
    }

    /// A few words around the first word of the question in what was said, else in the summary: "…then pricing, if there
    /// is time…", without the speaker's name. Nil when only the title or the guests have it.
    public func glimpse(of note: Note) -> String? {
        guard !keys.isEmpty else { return nil }
        return glimpse(note, count(note))
    }

    private func glimpse(_ note: Note, _ counted: Counted) -> String? {
        if let at = counted.first[Part.said] {
            let voices = Voices(names: note.names), names = (note.turns ?? []).compactMap { $0.who.isEmpty ? nil : voices.plain($0.who) + ": " }
            return Self.around(note.text, at: at, names: names)
        }
        return counted.first[Part.summary].flatMap { Self.around(note.summary ?? "", at: $0, names: []) }
    }

    /// The words of the line of `text` around the word that starts at byte `at`; a line that starts with one of `names`
    /// shows without it.
    private static func around(_ text: String, at: Int, names: [String]) -> String? {
        let bytes = Array(text.utf8)
        guard at < bytes.count else { return nil }
        var start = at, end = at
        while start > 0, bytes[start - 1] != 0x0A { start -= 1 }
        while end < bytes.count, bytes[end] != 0x0A { end += 1 }
        if let name = names.first(where: { bytes[start..<end].starts(with: $0.utf8) }), start + name.utf8.count <= at { start += name.utf8.count }
        let line = Array(bytes[start..<end]), words = line.split(separator: 0x20)
        guard let hit = words.firstIndex(where: { $0.endIndex > at - start }) else { return nil }
        let from = max(0, hit - glimpseBefore), to = min(words.count, hit + glimpseAfter + 1)
        let shown = words[from..<to].map { String(decoding: $0, as: UTF8.self) }.joined(separator: " ")
        return (from > 0 ? "…" : "") + shown + (to < words.count ? "…" : "")
    }

    /// How many words a glimpse shows before the word found, and after it.
    private static let glimpseBefore = 2, glimpseAfter = 4

    /// The parts of a note the search reads, in the order `count(_ note:)` reads them.
    private enum Part { static let summary = 2, said = 3 }

    private func scores(_ notes: [Note]) -> [Double] { Self.bm25(notes.map(count), keys: keys.count) }

    /// The `count` best. With `closeness`, how near each meeting is in meaning when it is in another language than the
    /// question, the last `byMeaning` places go to the nearest that the words did not find.
    public func best(_ notes: [Note], count: Int, closeness: [UUID: Double] = [:]) -> [Note] {
        let ranked = ranked(notes)
        guard !closeness.isEmpty else { return Array(ranked.prefix(count)) }
        var out = Array(ranked.prefix(max(0, count - Self.byMeaning))), taken = Set(out.map(\.id))
        let near = notes.filter { closeness[$0.id] != nil && !taken.contains($0.id) }
            .sorted { closeness[$0.id] ?? 0 > closeness[$1.id] ?? 0 }
        for note in near.prefix(count - out.count) + ranked where out.count < count && taken.insert(note.id).inserted { out.append(note) }
        return out
    }

    /// The `count` passages of the transcript that best answer the question and come close to the best one, each with
    /// the neighbour that scores higher, in the order they were said. Passages next to each other come as one.
    public func passages(of note: Note, count: Int) -> [String] {
        let voices = Voices(names: note.names)
        let all = note.shownTurns.flatMap { turn in
            Self.pieces(turn.sentences).map { (turn.who.isEmpty ? "" : voices.plain(turn.who) + ": ") + $0 }
        }
        guard !keys.isEmpty, !all.isEmpty else { return [] }
        let scores = Self.bm25(all.map { self.count([$0]) }, keys: keys.count), top = scores.max() ?? 0
        let best = Self.order(scores).filter { scores[$0] > 0 && scores[$0] >= top * Self.closeEnough }.prefix(count)
        var chosen = Set(best)
        for index in best {
            let before = index - 1, after = index + 1
            if after < all.count, before < 0 || scores[after] >= scores[before] { chosen.insert(after) } else if before >= 0 { chosen.insert(before) }
        }
        var runs: [[Int]] = []
        for index in chosen.sorted() {
            if let last = runs.last?.last, last + 1 == index { runs[runs.count - 1].append(index) } else { runs.append([index]) }
        }
        return runs.map { $0.map { all[$0] }.joined(separator: "\n") }
    }

    /// The best score first; equal scores keep their order.
    private static func order(_ scores: [Double]) -> [Int] {
        scores.indices.sorted { scores[$0] != scores[$1] ? scores[$0] > scores[$1] : $0 < $1 }
    }

    // MARK: Counting

    /// How often each word of the question is in these texts, and how many words they have.
    private struct Counted {
        var hits: [Int32]
        var length = 0
        /// Where in each text the first word of the question starts, in bytes.
        var first: [Int?]
    }

    private func count(_ note: Note) -> Counted {
        count([note.title ?? "", (note.guests ?? []).joined(separator: ", "), note.summary ?? "", note.text])
    }

    private func count(_ texts: [String]) -> Counted {
        var counted = Counted(hits: Array(repeating: 0, count: keys.count), first: Array(repeating: nil, count: texts.count))
        for (place, text) in texts.enumerated() {
            Self.scan(text) { key, start in
                counted.length += 1
                if let at = keys.firstIndex(of: key) {
                    counted.hits[at] += 1
                    if counted.first[place] == nil { counted.first[place] = start }
                }
            }
        }
        return counted
    }

    private static func bm25(_ documents: [Counted], keys: Int) -> [Double] {
        let total = Double(documents.count), average = max(1, Double(documents.reduce(0) { $0 + $1.length }) / total)
        let rarity = (0..<keys).map { key in
            let having = Double(documents.count { $0.hits[key] > 0 })
            return log(1 + (total - having + 0.5) / (having + 0.5))
        }
        return documents.map { document in
            let norm = k1 * (1 - b + b * Double(document.length) / average)
            return (0..<keys).reduce(0) { score, key in
                let hits = Double(document.hits[key])
                return hits == 0 ? score : score + rarity[key] * hits * (k1 + 1) / (hits + norm)
            }
        }
    }

    /// Sentences in order, cut so that no piece has more than `passageWords` words.
    private static func pieces(_ sentences: [String]) -> [String] {
        var out: [String] = [], open: [String] = [], words = 0
        func close() {
            if !open.isEmpty { out.append(open.joined(separator: " ")) }
            open = []
            words = 0
        }
        for sentence in sentences {
            let count = wordCount(sentence)
            if count > passageWords {
                close()
                let all = sentence.split(separator: " ")
                for start in stride(from: 0, to: all.count, by: passageWords) {
                    out.append(all[start..<min(all.count, start + passageWords)].joined(separator: " "))
                }
                continue
            }
            if words + count > passageWords { close() }
            open.append(sentence)
            words += count
        }
        close()
        return out
    }

    private static func wordCount(_ text: String) -> Int {
        var count = 0, inWord = false
        for byte in text.utf8 {
            let space = byte == 0x20 || byte == 0x0A || byte == 0x09
            if !space, !inWord { count += 1 }
            inWord = !space
        }
        return count
    }

    // MARK: Words

    /// Calls `body` with a key for the start of every word, and where the word starts in bytes. A word in plain letters is
    /// read byte by byte; one with an accent or another script is folded first. `folded` gets the start of each word as
    /// text, for tests.
    private static func scan(_ text: String, folded: ((String) -> Void)? = nil, _ body: (UInt64, Int) -> Void) {
        var text = text, table = plain
        table.withUnsafeBufferPointer { plain in text.withUTF8 { bytes in
            var index = 0, start = 0, key: UInt64 = 0, taken = 0, isPlain = true, inWord = false
            func end() {
                if isPlain {
                    body(key, start)
                    folded?(String(decoding: bytes[start..<min(index, start + stem)], as: UTF8.self).lowercased())
                } else {
                    let word = String(String(decoding: bytes[start..<index], as: UTF8.self)
                        .folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil).prefix(stem))
                    body(Self.key(word), start)
                    folded?(word)
                }
                inWord = false
            }
            while index < bytes.count {
                let byte = bytes[index]
                if byte < 0x80 {
                    if plain[Int(byte)] {
                        if !inWord { (inWord, start, key, taken, isPlain) = (true, index, 0, 0, true) }
                        if taken < stem { key = key << 8 | UInt64(byte | (byte <= 0x5A && byte >= 0x41 ? 0x20 : 0)); taken += 1 }
                    } else if inWord { end() }
                    index += 1
                    continue
                }
                let width = byte < 0xE0 ? 2 : byte < 0xF0 ? 3 : 4, next = min(bytes.count, index + width)
                if isLetter(bytes, index, next) {
                    if !inWord { (inWord, start, key, taken) = (true, index, 0, 0) }
                    isPlain = false
                } else if inWord { end() }
                index = next
            }
            if inWord { end() }
        } }
    }

    /// Digits and the letters a to z, either case.
    private static let plain: [Bool] = (0..<128).map { (0x30...0x39).contains($0) || (0x41...0x5A).contains($0) || (0x61...0x7A).contains($0) }

    /// The same key a plain word gets, or a hash with the top bit set when it is not plain after folding.
    private static func key(_ word: String) -> UInt64 {
        let utf8 = Array(word.utf8)
        if utf8.allSatisfy({ $0 < 0x80 }) { return utf8.reduce(0) { $0 << 8 | UInt64($1) } }
        return utf8.reduce(UInt64(0xcbf2_9ce4_8422_2325)) { ($0 ^ UInt64($1)) &* 0x100_0000_01b3 } | 1 << 63
    }

    private static func isLetter(_ bytes: UnsafeBufferPointer<UInt8>, _ start: Int, _ end: Int) -> Bool {
        guard let scalar = String(decoding: bytes[start..<end], as: UTF8.self).unicodeScalars.first else { return false }
        return scalar.properties.isAlphabetic || scalar.properties.numericType != nil || scalar.properties.generalCategory == .nonspacingMark
    }
}
