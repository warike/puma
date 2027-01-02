import SwiftUI

/// The two typefaces, and every size they are set in.
enum Typeface {
    private static func sans(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font { .custom("Figtree", size: size).weight(weight) }
    /// A key keeps its size whatever the person's text size, as the system's own keys do: the key does not grow.
    private static func key(_ size: CGFloat) -> Font { .custom("Figtree", fixedSize: size) }
    private static func serif(_ size: CGFloat) -> Font { .custom("EB Garamond", size: size) }

    static let noteTitle = serif(36)
    static let sheetTitle = serif(26)
    static let figure = serif(23)
    static let bigFigure = serif(40)
    static let initial = serif(18).weight(.semibold)
    static let pageTitle = sans(22, .medium)
    static let heading = sans(16, .medium)
    static let brand = sans(16, .bold)
    static let live = sans(15.5)
    static let reading = sans(14.5)
    static let readingTitle = sans(14.5, .bold)
    static let prompt = sans(14.5, .semibold)
    static let row = sans(14)
    static let rowStrong = sans(14, .medium)
    static let strong = sans(14, .semibold)
    static let body = sans(13.5)
    static let bodyStrong = sans(13.5, .medium)
    static let button = sans(13.5, .semibold)
    static let detail = sans(12.5)
    static let detailStrong = sans(12.5, .medium)
    static let small = sans(12)
    static let smallStrong = sans(12, .medium)
    static let caps = sans(11.5, .semibold)
    static let tiny = sans(7, .medium)
    /// A letter on a key of an iPhone and of an iPad, and a word on a key.
    static let letter = key(24)
    static let letterPad = key(28)
    static let keyWord = key(16)
    /// A glyph on a key: shift, delete, the globe, return. As the letters, it keeps its size.
    static let keyGlyph = symbol(19)
    /// The letter over a held key, and the accents of a held letter.
    static let keyBalloon = key(30)
    /// The words as they are heard on the iPhone and the iPad: on the keyboard, and on the recording sheet.
    static let liveKeys = sans(21)
    static let liveSheet = sans(22)
    /// The time and the name in the black bar.
    static let barTime = sans(15, .medium).monospacedDigit()
    static let bar = sans(15)

    /// Symbols follow the size of the text beside them.
    static func symbol(_ size: CGFloat, _ weight: Font.Weight = .medium) -> Font { .system(size: size, weight: weight) }
}
