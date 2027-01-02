import Foundation

/// What one side said before the other side spoke. `who` is empty when it is only the microphone: that can be anyone.
public struct Turn: Codable, Hashable, Sendable {
    public let who: String
    public var sentences: [String]
    /// While it is live: how many characters at the end of each sentence may still change.
    public var unsure: [Int] = []

    private enum CodingKeys: CodingKey { case who, sentences }

    public init(who: String, sentences: [String], unsure: [Int] = []) {
        self.who = who
        self.sentences = sentences
        self.unsure = unsure
    }

    public func unsure(at sentence: Int) -> Int { unsure.indices.contains(sentence) ? unsure[sentence] : 0 }
}

/// Puts the microphone and the call into one conversation, in the order things were said.
public enum Transcript {
    struct Sentence {
        let side: Side
        var words: [Word]
        let start: Double
        var end: Double
        /// Where its side's words go on after it.
        var next = 0
        /// Of the microphone: the call, heard back through the loudspeaker.
        var isEcho = false
        /// It ends in a full stop, a question or an exclamation, so no word after it joins it.
        var isClosed: Bool { words.last.map(Self.closes) ?? false }

        static func closes(_ word: Word) -> Bool { word.text.last.map { ".?!".contains($0) } == true && !word.text.hasSuffix("...") }
        /// The one who says most of it.
        var speaker: String? {
            words.compactMap(\.speaker).reduce(into: [:]) { $0[$1, default: 0] += 1 }.max { $0.value < $1.value }?.key
        }

        /// Short sentences said in one breath belong together.
        func continues(_ last: Sentence) -> Bool {
            last.side == side && last.speaker == speaker && start - last.end < 0.35
                && Word.join(last.words).count + Word.join(words).count < 130
        }
    }

    /// The microphone's words without the call coming back through the loudspeaker.
    public static func ownWords(room: [Word], call: [Word]) -> [Word] { own(room, call).flatMap(\.words) }

    public static func turns(room: [Word], call: [Word]) -> [Turn] {
        turns(of: ordered(room[...], call[...], echoes: call), theirs: hasTheirs(call))
    }

    /// There is someone on the other side: then the microphone is You.
    static func hasTheirs(_ call: [Word]) -> Bool { call.contains { !$0.isBreak } }

    /// The sentences of both sides in the order they were said, the ones the microphone heard back from the call
    /// marked. `echoes`: all the call's words, of which `call` may be the last.
    static func ordered(_ room: ArraySlice<Word>, _ call: ArraySlice<Word>, echoes: [Word]) -> [Sentence] {
        let own = sentences(room, .room).map { sentence in
            var marked = sentence
            marked.isEcho = !echoes.isEmpty && isEcho(sentence, of: echoes)
            return marked
        }
        return (own + sentences(call, .call)).sorted { $0.start < $1.start || $0.start == $1.start && $0.side == .room && $1.side == .call }
    }

    static func turns(of ordered: some Sequence<Sentence>, theirs: Bool) -> [Turn] {
        var lines: [Sentence] = []
        for sentence in ordered where !sentence.isEcho {
            if let last = lines.last, sentence.continues(last) {
                lines[lines.count - 1].words += sentence.words
                lines[lines.count - 1].end = sentence.end
            } else {
                lines.append(sentence)
            }
        }
        return lines.reduce(into: []) { out, line in
            let who = line.speaker ?? (theirs ? line.side.rawValue : "")
            if out.last?.who != who { out.append(Turn(who: who, sentences: [])) }
            let text = Word.join(line.words), sure = Word.join(line.words.prefix { !$0.isUnsure })
            out[out.count - 1].sentences.append(text)
            out[out.count - 1].unsure.append(text.count - sure.count)
        }
    }

    public static func text(_ turns: [Turn], voices: Voices = Voices()) -> String {
        turns.map { ($0.who.isEmpty ? "" : voices.plain($0.who) + ": ") + $0.sentences.joined(separator: " ") }
            .joined(separator: "\n\n")
    }

    /// One bubble of a transcript: a sentence, or a piece of one too long for a bubble. A page lays out lines one by one, as
    /// they come into view, so a long note with one speaker, or said without a stop, is not laid out whole.
    public struct Line: Hashable, Sendable, Identifiable {
        /// The turn it is in, and its place in that turn.
        public struct Place: Hashable, Sendable {
            public let turn: Int
            public let line: Int

            public init(turn: Int, line: Int) {
                self.turn = turn
                self.line = line
            }
        }

        public let id: Place
        public let who: String
        public let text: String
        /// How many characters at its end may still change.
        public let unsure: Int
        /// The first line of its turn carries the speaker's name.
        public var startsTurn: Bool { id.line == 0 }
    }

    /// The most characters a line holds: a longer sentence, said without a stop or a long silence, is cut at a space.
    public static let longestLine = 400

    /// The turns as lines to show. Their words are the turns' own: the lines of a sentence, joined by a space, are it.
    public static func lines(_ turns: [Turn]) -> [Line] {
        var out: [Line] = []
        for (turn, said) in turns.enumerated() {
            var line = 0
            for (sentence, text) in said.sentences.enumerated() {
                for piece in pieces(text, unsure: said.unsure(at: sentence)) {
                    out.append(Line(id: Line.Place(turn: turn, line: line), who: said.who, text: piece.text, unsure: piece.unsure))
                    line += 1
                }
            }
        }
        return out
    }

    /// A sentence cut at the last space before `longestLine`, or the first after it, with the characters at the end of
    /// the sentence that may change shared out to the pieces they are in.
    static func pieces(_ sentence: String, unsure: Int) -> [(text: String, unsure: Int)] {
        // A character is at least a byte, so a sentence of fewer bytes needs no counting.
        guard sentence.utf8.count > longestLine else { return [(sentence, unsure)] }
        var cut: [Substring] = [], rest = sentence[...]
        while let most = rest.index(rest.startIndex, offsetBy: longestLine, limitedBy: rest.endIndex), most < rest.endIndex,
              let space = rest[rest.index(after: rest.startIndex)...most].lastIndex(of: " ") ?? rest[most...].firstIndex(of: " ") {
            cut.append(rest[..<space])
            rest = rest[rest.index(after: space)...]
        }
        cut.append(rest)
        var after = sentence.count
        return cut.map { piece in
            after -= piece.count
            defer { after -= 1 }
            return (String(piece), min(piece.count, max(0, unsure - after)))
        }
    }

    /// One conversation after another; the same speaker goes on in the same turn.
    public static func join(_ first: [Turn], _ second: [Turn]) -> [Turn] {
        guard let last = first.last, let next = second.first, last.who == next.who else { return first + second }
        var both = last
        both.unsure = last.sentences.indices.map(last.unsure(at:)) + next.unsure
        both.sentences += next.sentences
        return first.dropLast() + [both] + second.dropFirst()
    }

    /// The turns that contain `text`, once for each sentence with it.
    public static func hits(of text: String, in turns: [Turn]) -> [Int] {
        guard !text.isEmpty else { return [] }
        return turns.enumerated().flatMap { index, turn in
            turn.sentences.filter { $0.localizedCaseInsensitiveContains(text) }.map { _ in index }
        }
    }

    private static func own(_ room: [Word], _ call: [Word]) -> [Sentence] {
        sentences(room[...], .room).filter { call.isEmpty || !isEcho($0, of: call) }
    }

    /// Cuts where a sentence ends. A pause to think is not an end; a long silence is.
    private static func sentences(_ words: ArraySlice<Word>, _ side: Side) -> [Sentence] {
        var out: [Sentence] = [], open: [Word] = [], next = words.startIndex
        func close() {
            if let first = open.first, let last = open.last {
                out.append(Sentence(side: side, words: open, start: first.start, end: last.end, next: next))
            }
            open = []
        }
        for (index, word) in zip(words.indices, words) where !word.isBreak {
            if let last = open.last, word.start - last.end > 4 { close() }
            open.append(word)
            next = index + 1
            if Sentence.closes(word) { close() }
        }
        close()
        return out
    }

    /// Without headphones the microphone hears the call from the speakers: the same words at the same time.
    static func isEcho(_ sentence: Sentence, of call: [Word]) -> Bool {
        // Words come in order of time, so jump to the ones near this sentence.
        var low = 0, high = call.count
        while low < high {
            let middle = (low + high) / 2
            if call[middle].end > sentence.start - 1.5 { high = middle } else { low = middle + 1 }
        }
        let near = Set(call[low...].prefix { $0.start < sentence.end + 1.5 }.map(\.plain))
        let same = sentence.words.filter { near.contains($0.plain) }.count
        return Double(same) >= 0.6 * Double(sentence.words.count)
    }
}
