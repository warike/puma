import SwiftUI

/// The two typefaces, and every size they are set in.
enum Typeface {
    private static func sans(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font { .custom("Figtree", size: size).weight(weight) }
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

    /// Symbols follow the size of the text beside them.
    static func symbol(_ size: CGFloat, _ weight: Font.Weight = .medium) -> Font { .system(size: size, weight: weight) }
}
