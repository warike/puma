import SwiftUI

/// What a piece of text is. A screen names the role; the look is set here.
public enum TextStyle {
    case noteTitle, sheetTitle, pageTitle, heading, brand, figure, bigFigure, live
    case reading, readingTitle, prompt, row, rowStrong, strong, body, bodyStrong, button, detail, detailStrong, small, smallStrong
    /// Small capitals over a group.
    case caps

    var font: Font {
        switch self {
        case .noteTitle: Typeface.noteTitle
        case .sheetTitle: Typeface.sheetTitle
        case .pageTitle: Typeface.pageTitle
        case .heading: Typeface.heading
        case .brand: Typeface.brand
        case .figure: Typeface.figure
        case .bigFigure: Typeface.bigFigure
        case .live: Typeface.live
        case .reading: Typeface.reading
        case .readingTitle: Typeface.readingTitle
        case .prompt: Typeface.prompt
        case .row: Typeface.row
        case .rowStrong: Typeface.rowStrong
        case .strong: Typeface.strong
        case .body: Typeface.body
        case .bodyStrong: Typeface.bodyStrong
        case .button: Typeface.button
        case .detail: Typeface.detail
        case .detailStrong: Typeface.detailStrong
        case .small: Typeface.small
        case .smallStrong: Typeface.smallStrong
        case .caps: Typeface.caps
        }
    }

    var tracking: CGFloat {
        switch self {
        case .noteTitle: -0.7
        case .sheetTitle, .brand: -0.4
        case .caps: 0.9
        default: 0
        }
    }

    var lineSpacing: CGFloat {
        switch self {
        case .reading: 8
        case .detail, .row, .body: 3
        default: 0
        }
    }
}

public enum Tone {
    case ink, soft, faint, mine, alarm, onStrong
    /// On a green card.
    case onGreen, onGreenSoft
    case island, islandSoft

    var color: Color {
        switch self {
        case .ink: Palette.ink
        case .soft: Palette.soft
        case .faint: Palette.faint
        case .mine: Palette.mine
        case .alarm: Palette.alarm
        case .onStrong: Palette.onStrong
        case .onGreen: Palette.white
        case .onGreenSoft: Palette.onGreenSoft
        case .island: Palette.Island.ink
        case .islandSoft: Palette.Island.soft
        }
    }
}

extension View {
    public func textStyle(_ style: TextStyle, _ tone: Tone = .ink) -> some View {
        font(style.font).lineSpacing(style.lineSpacing).tracking(style.tracking).foregroundStyle(tone.color)
            .textCase(style == .caps ? .uppercase : nil)
    }

    /// Numbers that change in place without moving what stands beside them.
    public func steadyNumbers() -> some View { monospacedDigit() }
}

extension Text {
    /// The hint while dictating, with the key that finishes in bold.
    public static func finishHint(key: String) -> Text { Text("Press \(Text(key).bold()) to finish and paste") }

    /// A name with its key after it, in bold.
    public static func named(_ name: LocalizedStringKey, key: String) -> Text { Text("\(Text(name)) \(Text(key).bold())") }
}
