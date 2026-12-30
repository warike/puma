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

    public static func join(_ words: some Sequence<Word>) -> String {
        var out = ""
        for word in words {
            if !out.isEmpty, !word.joinsPrevious, !out.hasSuffix("\n") { out += " " }
            out += word.text
        }
        return out.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

/// A finished recording, read as well as it can be.
public struct Heard: Sendable {
    public let words: [Word]
    public let sound: [Int16]
    public let language: String
    /// It sounded like this language, which is not one of the chosen.
    public let otherLanguage: String?

    public var seconds: Double { Sound.seconds(sound.count) }

    public init(words: [Word], sound: [Int16], language: String, otherLanguage: String? = nil) {
        self.words = words
        self.sound = sound
        self.language = language
        self.otherLanguage = otherLanguage
    }
}
