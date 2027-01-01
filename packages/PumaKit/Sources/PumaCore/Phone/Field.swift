/// What the field the Puma keyboard types in asks for (`UITextInputTraits`): when a capital comes, which keys it needs,
/// and the word on its return key. Built from UIKit's own numbers, so the keyboard's entry point only hands them over.
public struct Field: Equatable, Sendable {
    /// When a letter is a capital by itself, numbered as `UITextAutocapitalizationType`.
    public enum Capitals: Int, Sendable { case none, words, sentences, all }

    /// Which keys the field needs: letters, letters opening on the figures, letters with what an address or a search
    /// needs beside the space, or the pad of digits.
    public enum Kind: Equatable, Sendable { case letters, figures, email, web, search, digits, decimal }

    /// The return key, numbered as `UIReturnKeyType`.
    public enum Return: Int, Sendable {
        case plain, go, google, join, next, route, search, send, yahoo, done, emergencyCall, goOn

        /// The word the key shows; nil: the return glyph.
        public var word: String? {
            switch self {
            case .plain: nil
            case .go: "go"
            case .google, .search, .yahoo: "search"
            case .join: "join"
            case .next: "next"
            case .route: "route"
            case .send: "send"
            case .done: "done"
            case .emergencyCall: "Emergency call"
            case .goOn: "continue"
            }
        }
    }

    public let capitals: Capitals
    public let kind: Kind
    public let returnKey: Return

    public init(capitals: Capitals = .sentences, kind: Kind = .letters, returnKey: Return = .plain) {
        self.capitals = capitals
        self.kind = kind
        self.returnKey = returnKey
    }

    /// From UIKit's numbers for the field's capitals, keyboard and return key; one it does not know is the plain one.
    public init(capitals: Int?, keyboard: Int?, returnKey: Int?) {
        self.init(capitals: capitals.flatMap(Capitals.init) ?? .sentences, kind: Self.kind(keyboard ?? 0), returnKey: returnKey.flatMap(Return.init) ?? .plain)
    }

    /// `UIKeyboardType`: 2 numbers and punctuation, 3 a web address, 4, 5 and 11 digits, 7 an e-mail address, 8 digits
    /// with a decimal point, 10 a web search; the rest are letters.
    private static func kind(_ keyboard: Int) -> Kind {
        switch keyboard {
        case 2: .figures
        case 3: .web
        case 4, 5, 11: .digits
        case 7: .email
        case 8: .decimal
        case 10: .search
        default: .letters
        }
    }

    /// Whether the next letter is a capital, as the field asks, after `before`, the text before the cursor.
    public func wantsCapital(after before: String) -> Bool {
        switch capitals {
        case .none: return false
        case .all: return true
        case .words: return before.last.map { $0.isWhitespace } ?? true
        case .sentences:
            guard let last = before.last else { return true }
            if last.isNewline { return true }
            let trimmed = before.reversed().drop { $0 == " " }
            guard let end = trimmed.first else { return true }
            return last == " " && ".!?".contains(end)
        }
    }
}
