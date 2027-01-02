/// Which keys the letter keyboard shows: capitals for the next letter only, small letters, capitals locked, figures, or
/// the symbols behind the figures. Where it opens, and when a capital comes back, the field says (`Typing`).
public enum KeyPlane: Equatable, Sendable {
    case capitals, small, locked, figures, symbols

    /// What moves it: a letter or figure typed, the shift key (`#+=` among the figures), shift tapped twice, the key that
    /// changes letters for figures and back (`123` and `ABC`), the space, and the field asking for a capital or not.
    public enum Press: Equatable, Sendable { case letter, shift, lock, flip, space, field(capital: Bool) }

    /// The one place the plane moves. A capital is for one letter, locked capitals for all until shift; shift turns
    /// capitals and small letters into each other, and figures and symbols; `ABC` and a space after figures bring back
    /// small letters. The field moves only capitals and small letters.
    public func after(_ press: Press) -> KeyPlane {
        switch (self, press) {
        case (.capitals, .letter), (.capitals, .shift), (.locked, .shift), (.locked, .lock): .small
        case (.small, .shift): .capitals
        case (.small, .lock), (.capitals, .lock): .locked
        case (.figures, .shift): .symbols
        case (.symbols, .shift): .figures
        case (.capitals, .flip), (.small, .flip), (.locked, .flip): .figures
        case (.figures, .flip), (.symbols, .flip), (.figures, .space), (.symbols, .space): .small
        case (.capitals, .field(let capital)), (.small, .field(let capital)): capital ? .capitals : .small
        case (.small, .letter), (.locked, .letter), (.figures, .letter), (.symbols, .letter), (.figures, .lock), (.symbols, .lock),
             (.capitals, .space), (.small, .space), (.locked, .space), (.locked, .field), (.figures, .field), (.symbols, .field): self
        }
    }

    /// The three rows of keys between the edges, in the order of the system's keyboard.
    public var rows: [[String]] {
        switch self {
        case .capitals, .locked: Self.split(["QWERTYUIOP", "ASDFGHJKL", "ZXCVBNM"])
        case .small: Self.split(["qwertyuiop", "asdfghjkl", "zxcvbnm"])
        case .figures: Self.split(["1234567890", "-/:;()$&@\"", ".,?!'"])
        case .symbols: Self.split(["[]{}#%^*+=", "_\\|~<>€£¥•", ".,?!'"])
        }
    }

    /// A letter as this plane types it: small among small letters, a capital among capitals. A second finger may land
    /// on a key drawn before the first one's letter changed the plane, as the "I" of "Hi": it counts as the keys are now.
    public func typing(_ text: String) -> String {
        guard text.count == 1, text.first?.isLetter == true else { return text }
        return switch self {
        case .small: text.lowercased()
        case .capitals, .locked: text.uppercased()
        case .figures, .symbols: text
        }
    }

    /// A key as this plane has it: a letter in its case, any other key as it is.
    public func typing(_ key: Key) -> Key { if case .text(let text) = key { .text(typing(text)) } else { key } }

    /// Whether the letters are shown at all: the key at the left of the third row is shift, or `#+=`.
    public var isLetters: Bool { self == .capitals || self == .small || self == .locked }

    private static func split(_ lines: [String]) -> [[String]] { lines.map { $0.map(String.init) } }
}
