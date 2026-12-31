import Foundation
import SwiftUI
@testable import PumaUI
import Testing

/// Every icon keeps `Space.edge` from the border of the shape it sits in.
@MainActor @Suite struct EdgeTests {
    private let count = IslandModel.choices
    private let stage = CGRect(origin: .zero, size: Metrics.Island.window)

    /// As the island has them: the ends rest beside the camera, the others behind it.
    private func rest(of icon: Int) -> LiquidIcon.Rest { icon == 0 ? .left : icon == count - 1 ? .right : .behindCamera }

    /// The forms that hold icons: at rest, and the open row with its bump under each icon and at every point between.
    private func forms(notch: Double) -> [(name: String, outline: LiquidOutline)] {
        var forms = [(name: "at rest", outline: IslandLayout.outline(wings: .rest, panel: .none, pointed: 0, notch: notch))]
        for pointed in 0..<count {
            forms.append((name: "open at \(pointed)", outline: IslandLayout.outline(wings: .rest, panel: .choices, pointed: pointed, notch: notch)))
        }
        let open = IslandLayout.outline(wings: .rest, panel: .choices, pointed: 0, notch: notch)
        for at in stride(from: LiquidRow.place(of: 0, in: count), through: LiquidRow.place(of: count - 1, in: count), by: 5) {
            let moved = LiquidOutline(width: open.width, depth: open.depth, softness: open.softness, content: open.content, bump: open.bump, bumpAt: at)
            forms.append((name: "open, bump at \(Int(at))", outline: moved))
        }
        return forms
    }

    @Test func everyIconOfTheIslandKeepsItsRoomFromTheOutline() {
        for notch in stride(from: Metrics.Island.notch, through: Metrics.Island.notch + 25, by: 5) {
            for form in forms(notch: notch) {
                let spring = LiquidSpring(form.outline), border = LiquidShape(spring: spring).path(in: stage)
                for icon in 0..<count {
                    let place = LiquidPlace(icon, of: count, rest: rest(of: icon), in: spring)
                    guard place.shown > 0.5 else { continue }
                    let gap = EdgeRoom.gap(place.box.offsetBy(dx: stage.midX, dy: 0), radius: .infinity, in: border)
                    #expect(gap >= Space.edge, "\(form.name), camera \(Int(notch)): icon \(icon) is \(String(format: "%.1f", gap)) pt from the outline")
                }
            }
        }
    }

    @Test func theGapIsMeasuredFromTheNearestBorder() {
        let card = RoundedRectangle(cornerRadius: 12).path(in: CGRect(x: 0, y: 0, width: 100, height: 60))
        #expect(abs(EdgeRoom.gap(CGRect(x: 40, y: 10, width: 20, height: 20), radius: 0, in: card) - 10) < 0.1)
        #expect(EdgeRoom.gap(CGRect(x: 2, y: 2, width: 20, height: 20), radius: 0, in: card) < 1, "a square corner in a round one")
        #expect(EdgeRoom.gap(CGRect(x: 95, y: 20, width: 20, height: 20), radius: 0, in: card) < 0, "out of the shape")
    }
}
