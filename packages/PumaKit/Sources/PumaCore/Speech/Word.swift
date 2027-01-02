import Foundation

/// One word as it was heard, with its time in the recording.
public struct Word: Sendable, Equatable {
    public let text: String
    public var start: Double
    public var end: Double
    /// Written against the word before it, without a space.
    public let joinsPrevious: Bool
    /// Known after the recording.
    public var speaker: String?
    /// Still being heard: it may change.
    public var isUnsure: Bool

    public init(_ text: String, start: Double, end: Double, joinsPrevious: Bool = false, speaker: String? = nil, isUnsure: Bool = false) {
        self.text = text
        self.start = start
        self.end = end
        self.joinsPrevious = joinsPrevious
        self.speaker = speaker
        self.isUnsure = isUnsure
    }

    /// A line or paragraph break put between words.
    var isBreak: Bool { text.allSatisfy(\.isNewline) }
    /// Without case and punctuation, to compare.
    var plain: String { text.lowercased().filter { $0.isLetter || $0.isNumber } }

    public func later(by seconds: Double) -> Word {
        var word = self
        word.start += seconds
        word.end += seconds
        return word
    }

    public func marked(unsure: Bool) -> Word {
        var word = self
        word.isUnsure = unsure
        return word
    }

    /// The most words that stand on a screen as they are heard: more than its few lines hold, and never the whole of a
    /// long meeting, which would be laid out again with every word.
    public static let onScreen = 80

    /// The newest words, as many as stand on a screen.
    public static func newest(_ words: [Word]) -> String { join(words.suffix(onScreen)) }

    /// The end of a text still being heard: at most `most` characters, from the start of a word. What a few lines of live
    /// words show, so a long dictation is not laid out whole at every beat.
    public static func newest(_ text: String, most: Int) -> String {
        guard text.count > most else { return text }
        let end = text.suffix(most)
        guard let space = end.firstIndex(where: \.isWhitespace) else { return String(end) }
        return String(end[end.index(after: space)...])
    }

    public static func join(_ words: some Sequence<Word>) -> String {
        var out = ""
        for word in words {
            if !out.isEmpty, !word.joinsPrevious, !out.hasSuffix("\n") { out += " " }
            out += word.text
        }
        return out.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

/// A finished recording, read as well as it can be. Its sound is not kept.
public struct Heard: Sendable {
    public let words: [Word]
    public let seconds: Double
    public let language: String
    /// It sounded like this language, which is not one of the chosen.
    public let otherLanguage: String?

    public init(words: [Word], seconds: Double, language: String, otherLanguage: String? = nil) {
        self.words = words
        self.seconds = seconds
        self.language = language
        self.otherLanguage = otherLanguage
    }
}
