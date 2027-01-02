import Foundation

/// What the keys of the Puma keyboard do to the field, as the system's keyboard does: capitals as the field asks, caps
/// lock on a double tap of shift, a full stop on a double space, a held delete that takes words. No autocorrect; nothing
/// typed is kept beyond the last key and when it was pressed, and nothing is sent anywhere.
public struct Typing: Equatable, Sendable {
    /// What is done to the field the keyboard types in.
    public enum Edit: Equatable, Sendable {
        case insert(String)
        /// Delete this many characters before the cursor.
        case delete(Int)
        /// Move the cursor by this many characters, back when less than 0.
        case move(Int)
        case nextKeyboard
    }

    /// The last key pressed and when: a second shift or space soon after it is a double tap.
    private struct Press: Equatable, Sendable {
        let key: Key
        let at: Date
    }

    public private(set) var plane = KeyPlane.capitals
    public private(set) var field = Field()
    private var last: Press?

    /// A second tap within this time is a double tap.
    public static let doubleTap: TimeInterval = 0.35
    /// A key held this long shows its accents, or makes the space move the cursor.
    public static let hold = Duration.milliseconds(450)
    /// A held delete repeats after this, then this often, and after this many repeats takes a word at a time.
    public static let firstRepeat = Duration.milliseconds(500)
    public static let repeatEvery = Duration.milliseconds(100)
    public static let wordsAfter = 12
    /// How far the finger goes on the held space to move the cursor by one character.
    public static let pointsPerCharacter = 9.0

    public init() {}

    /// The keyboard came up in a field, with `before` before the cursor: the keys it opens on.
    public mutating func enter(_ field: Field, before: String) {
        self.field = field
        plane = field.kind == .figures ? .figures : .small
        last = nil
        settle(before)
    }

    /// The text around the cursor changed without a key, as when the person moved the cursor: capitals follow.
    public mutating func textChanged(before: String) { settle(before) }

    /// What a key's press does, at `now`, with `before` before the cursor.
    public mutating func press(_ key: Key, at now: Date, before: String) -> [Edit] {
        let isDouble = last.map { $0.key == key && now.timeIntervalSince($0.at) < Self.doubleTap } ?? false
        last = isDouble ? nil : Press(key: key, at: now)
        let edits: [Edit]
        switch key {
        case .text(let text):
            edits = [.insert(plane.typing(text))]
            plane = plane.after(.letter)
        case .space:
            edits = isDouble && Self.endsAWord(before) ? [.delete(1), .insert(". ")] : [.insert(" ")]
            plane = plane.after(.space)
        case .newLine: edits = [.insert("\n")]
        case .delete: edits = [.delete(Self.deletion(before: before, repeats: 0))]
        case .shift:
            plane = plane.after(isDouble && plane.isLetters ? .lock : .shift)
            edits = []
        case .flip:
            plane = plane.after(.flip)
            edits = []
        case .globe: edits = [.nextKeyboard]
        }
        // Shift and 123 change only the keys: the field's capitals follow what is typed, not them.
        if !edits.isEmpty { settle(Self.apply(edits, to: before)) }
        return edits
    }

    /// A held delete, at its `repeats`th repeat.
    public mutating func delete(repeats: Int, before: String) -> [Edit] {
        let edits = [Edit.delete(Self.deletion(before: before, repeats: repeats))]
        settle(Self.apply(edits, to: before))
        return edits
    }

    /// An accent chosen on a held letter.
    public mutating func type(_ accent: String, before: String) -> [Edit] {
        last = nil
        plane = plane.after(.letter)
        settle(before + accent)
        return [.insert(accent)]
    }

    private mutating func settle(_ before: String) { plane = plane.after(.field(capital: field.wantsCapital(after: before))) }

    /// The first space after a word: a second one soon after makes it a full stop.
    static func endsAWord(_ before: String) -> Bool {
        guard before.last == " ", let end = before.dropLast().last else { return false }
        return end.isLetter || end.isNumber
    }

    /// How many characters a delete takes: one, and from `wordsAfter` repeats on, the word before the cursor with the
    /// spaces after it.
    public static func deletion(before: String, repeats: Int) -> Int {
        guard repeats >= wordsAfter else { return 1 }
        let spaces = before.reversed().prefix { $0.isWhitespace }.count
        let word = before.dropLast(spaces).reversed().prefix { !$0.isWhitespace }.count
        return max(1, spaces + word)
    }

    static func apply(_ edits: [Edit], to before: String) -> String {
        edits.reduce(before) { text, edit in
            switch edit {
            case .insert(let added): text + added
            case .delete(let count): String(text.dropLast(count))
            case .move, .nextKeyboard: text
            }
        }
    }

    /// The accents a held letter offers, for Spanish, Dutch, German and French; none for a key without.
    public static func accents(of text: String) -> [String] {
        let small = text.lowercased()
        guard let found = accentTable[small] else { return [] }
        return small == text ? found : found.map { $0.uppercased() }.filter { $0.count == 1 }
    }

    private static let accentTable: [String: [String]] = [
        "a": ["à", "á", "â", "ä", "æ"], "e": ["è", "é", "ê", "ë"], "i": ["í", "î", "ï"], "o": ["ó", "ô", "ö", "œ"],
        "u": ["ù", "ú", "û", "ü"], "c": ["ç"], "n": ["ñ"], "y": ["ÿ"], "s": ["ß"], "?": ["¿"], "!": ["¡"],
        "\"": ["«", "»", "„", "“", "”"], "'": ["‘", "’"], "-": ["–", "—"],
    ]
}
