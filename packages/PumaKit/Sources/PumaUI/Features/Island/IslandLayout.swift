import Foundation

/// How large the black shape is for what it shows. Widths grow with the camera area, so both wings always fit.
enum IslandLayout {
    private static let lettersInLine = 50

    static func outline(wings: IslandModel.Wings, panel: IslandModel.Panel, notch: Double) -> LiquidOutline {
        switch panel {
        case .none:
            wings == .rest ? LiquidOutline(width: notch + 96, height: 40, radius: 14, flare: 14) : LiquidOutline(width: notch + 160, height: 40, radius: 16, flare: 14)
        case .choices: LiquidOutline(width: max(348, notch + 160), height: 132, radius: 32, flare: 20)
        case .hint: LiquidOutline(width: notch + 160, height: 70, radius: 24, flare: 18)
        case .notice(let text), .words(let text): LiquidOutline(width: 404, height: 54 + 18 * lines(text), radius: 28, flare: 20)
        case .talk: LiquidOutline(width: 404, height: 248, radius: 30, flare: 22)
        case .card(.call): LiquidOutline(width: 404, height: 108, radius: 30, flare: 20)
        case .card(.stopped): LiquidOutline(width: 360, height: 110, radius: 30, flare: 20)
        case .card(.question): LiquidOutline(width: 372, height: 160, radius: 30, flare: 20)
        }
    }

    private static func lines(_ text: String) -> Double { Double((text.count + lettersInLine - 1) / lettersInLine) }
}
