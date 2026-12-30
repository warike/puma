import Foundation

/// A language the speech models know. Which of them to listen for is the person's choice.
public struct Language: Sendable, Hashable, Identifiable {
    public let code: String
    public let name: String
    /// The file of the model that knows it, without its ending.
    public let model: String

    public var id: String { code }

    public static let all = family("en-es-it-pt", [("en", "English"), ("es", "Spanish"), ("it", "Italian"), ("pt", "Portuguese")])
        + family("nl-sv-no-da-is-af", [
            ("nl", "Dutch"), ("sv", "Swedish"), ("no", "Norwegian"), ("da", "Danish"), ("is", "Icelandic"), ("af", "Afrikaans"),
        ])

    /// What a new person starts with.
    public static let usual = ["en", "es", "nl"]

    public static func named(_ code: String) -> Language? { all.first { $0.code == code } }
    public static func name(of code: String) -> String { named(code)?.name ?? code }

    private static func family(_ model: String, _ languages: [(String, String)]) -> [Language] {
        languages.map { Language(code: $0.0, name: $0.1, model: model) }
    }
}

/// Where in a recording a language began.
public struct LanguageChange: Sendable, Equatable {
    public let from: Int
    public let code: String

    public init(from: Int, code: String) {
        self.from = from
        self.code = code
    }

    /// The language spoken longest in a recording of `count` samples.
    public static func longest(of changes: [LanguageChange], in count: Int) -> String? {
        let ends = changes.dropFirst().map(\.from) + [count]
        let lengths = zip(changes, ends).reduce(into: [String: Int]()) { $0[$1.0.code, default: 0] += $1.1 - $1.0.from }
        return lengths.max { $0.value < $1.value }?.key
    }
}
