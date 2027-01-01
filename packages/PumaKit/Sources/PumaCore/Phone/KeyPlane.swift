/// Which keys the letter keyboard shows: capitals for the next letter only, small letters, figures, or the symbols
/// behind the figures. It opens on capitals, as the system's keyboard does at the start of a text.
public enum KeyPlane: Equatable, Sendable {
    case capitals, small, figures, symbols

    /// What moves it: a letter or figure typed, the shift key (`#+=` among the figures), or the key that changes
    /// letters for figures and back (`123` and `ABC`).
    public enum Press: Sendable { case letter, shift, flip }

    /// The one place the plane moves. A capital is for one letter; shift turns capitals and small letters into each
    /// other, and figures and symbols; `ABC` brings back small letters. A figure or a small letter typed moves nothing.
    public func after(_ press: Press) -> KeyPlane {
        switch (self, press) {
        case (.capitals, .letter), (.capitals, .shift): .small
        case (.small, .shift): .capitals
        case (.figures, .shift): .symbols
        case (.symbols, .shift): .figures
        case (.capitals, .flip), (.small, .flip): .figures
        case (.figures, .flip), (.symbols, .flip): .small
        case (.small, .letter), (.figures, .letter), (.symbols, .letter): self
        }
    }

    /// The three rows of keys between the edges, in the order of the system's keyboard.
    public var rows: [[String]] {
        switch self {
        case .capitals: Self.split(["QWERTYUIOP", "ASDFGHJKL", "ZXCVBNM"])
        case .small: Self.split(["qwertyuiop", "asdfghjkl", "zxcvbnm"])
        case .figures: Self.split(["1234567890", "-/:;()$&@\"", ".,?!'"])
        case .symbols: Self.split(["[]{}#%^*+=", "_\\|~<>€£¥•", ".,?!'"])
        }
    }

    /// Whether the letters are shown at all: the key at the left of the third row is shift, or `#+=`.
    public var isLetters: Bool { self == .capitals || self == .small }

    private static func split(_ lines: [String]) -> [[String]] { lines.map { $0.map(String.init) } }
}
