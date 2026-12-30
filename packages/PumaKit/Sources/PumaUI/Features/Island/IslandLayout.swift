import Foundation

/// How large the black shape is for what it shows. Widths grow with the camera area, so both wings always fit.
enum IslandLayout {
    private static let lettersInLine = 50

    /// `pointed`: the icon of the open row that the pointer is on.
    static func outline(wings: IslandModel.Wings, panel: IslandModel.Panel, pointed: Int, notch: Double) -> LiquidOutline {
        switch panel {
        case .none where wings == .rest: LiquidOutline(width: notch + 73, depth: 35, softness: 6, content: notch + 80)
        case .none: LiquidOutline(width: notch + 171, depth: 35, softness: 6, content: notch + 176)
        case .choices:
            LiquidOutline(width: max(236, notch + 51), depth: 66, softness: 12, content: 300, bump: 30, bumpAt: LiquidRow.place(of: pointed, in: IslandModel.choices))
        case .hint: LiquidOutline(width: notch + 175, depth: 62, softness: 10, content: notch + 176)
        case .notice(let text), .words(let text): LiquidOutline(width: 416, depth: 56 + 18 * lines(text), softness: 11, content: 404)
        case .talk: LiquidOutline(width: 424, depth: 238, softness: 13, content: 404)
        case .card(.call): LiquidOutline(width: 416, depth: 100, softness: 11, content: 404)
        case .card(.stopped): LiquidOutline(width: 380, depth: 98, softness: 11, content: 360)
        case .card(.question): LiquidOutline(width: 392, depth: 152, softness: 12, content: 372)
        }
    }

    private static func lines(_ text: String) -> Double { Double((text.count + lettersInLine - 1) / lettersInLine) }
}
