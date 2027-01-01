import Foundation
import PumaCore
@testable import PumaUI
import Testing

@Suite struct PointerTests {
    private let frame = CGRect(x: 524, y: 797, width: 680, height: 320)
    private var rest: LiquidOutline { IslandLayout.outline(wings: .rest, panel: .none, pointed: 0, notch: 185) }

    @Test func aMoveFarAwayMeasuresNothingAndChangesNothing() {
        var pointer = IslandPointer(), measured = 0
        let reach = { () -> IslandReach in
            measured += 1
            return IslandReach(outline: rest, frame: frame)
        }
        for step in 0..<1_000 { #expect(pointer.move(to: CGPoint(x: Double(step), y: 100), reach: reach) == nil) }
        #expect(measured == 1, "the shape is measured once, not at each move")
        #expect(pointer.move(to: CGPoint(x: frame.midX, y: frame.maxY - 10), reach: reach) == true)
        #expect(pointer.move(to: CGPoint(x: frame.midX + 1, y: frame.maxY - 10), reach: reach) == nil, "only a change is told")
        #expect(pointer.move(to: CGPoint(x: 10, y: 10), reach: reach) == false)
        pointer.forget()
        _ = pointer.move(to: CGPoint(x: 10, y: 10), reach: reach)
        #expect(measured == 2)
    }

    @Test func theQuickTestKeepsAllOfTheBlackAroundTheCamera() {
        let panels: [IslandModel.Panel] = [.none, .choices, .talk, .hint(key: "fn"), .toast(Toast(.plain, "a")), .card(.call(.init(title: "a", when: "Now"))), .card(.stopped)]
        let reach = Metrics.Island.reach
        for panel in panels {
            for pointed in 0..<IslandModel.choices {
                let outline = IslandLayout.outline(wings: .rest, panel: panel, pointed: pointed, notch: 185), island = IslandReach(outline: outline, frame: frame)
                for across in stride(from: -outline.width / 2 - reach, through: outline.width / 2 + reach, by: 3) {
                    let edge = outline.depth(at: across) + reach - 0.01
                    #expect(island.contains(CGPoint(x: frame.midX + across, y: frame.maxY - edge)), "the edge at \(across) of \(panel)")
                    #expect(!island.contains(CGPoint(x: frame.midX + across, y: frame.maxY - edge - 0.1)))
                }
                #expect(!island.contains(CGPoint(x: frame.midX, y: frame.maxY + reach + 0.1)))
            }
        }
    }

    @Test func theQuickTestKeepsAllOfThePillAtEitherSide() {
        let forms: [(IslandModel.Wings, IslandModel.Panel)] = [(.rest, .none), (.none, .choices), (.noting, .talk), (.dictating, .none), (.none, .card(.stopped))]
        let reach = Metrics.Island.reach
        for (wings, panel) in forms {
            for isLeft in [true, false] {
                let areas = SideLayout.areas(wings: wings, panel: panel), island = IslandReach(areas: areas, isLeft: isLeft, frame: frame)
                for area in areas.map({ $0.insetBy(dx: -reach + 0.01, dy: -reach + 0.01) }) {
                    for corner in [CGPoint(x: area.minX, y: area.minY), CGPoint(x: area.maxX, y: area.maxY), CGPoint(x: area.midX, y: area.midY)] {
                        let point = CGPoint(x: isLeft ? frame.minX + corner.x : frame.maxX - corner.x, y: frame.midY - corner.y)
                        #expect(island.contains(point), "\(corner) of \(wings) \(panel), left: \(isLeft)")
                    }
                }
                #expect(!island.contains(CGPoint(x: isLeft ? frame.maxX + 1 : frame.minX - 1, y: frame.midY)))
            }
        }
    }
}
