import Foundation

/// Where the black of one form of the island is on the screen. Worked out once for each form, so a move of the pointer far
/// from it costs one comparison.
struct IslandReach {
    private enum Shape {
        case notch(LiquidOutline)
        /// Measured from the edge of the window at the side of the screen, and from its middle, down; `isLeft`: that edge.
        case side([CGRect], isLeft: Bool)
    }

    private let shape: Shape
    private let frame: CGRect
    /// Holds all of the black and a little more: a point outside it is outside.
    let bounds: CGRect

    /// The black around the camera, hanging from the top of a window with this frame.
    init(outline: LiquidOutline, frame: CGRect) {
        let reach = Metrics.Island.reach, half = outline.width / 2 + reach, deepest = outline.depth + outline.bump + reach
        shape = .notch(outline)
        self.frame = frame
        bounds = CGRect(x: frame.midX - half, y: frame.maxY - deepest, width: 2 * half, height: deepest + reach).insetBy(dx: -1, dy: -1)
    }

    /// The parts at the side, in a window with this frame at the left or the right of the screen.
    init(areas: [CGRect], isLeft: Bool, frame: CGRect) {
        let reach = Metrics.Island.reach, areas = areas.map { $0.insetBy(dx: -reach, dy: -reach) }
        shape = .side(areas, isLeft: isLeft)
        self.frame = frame
        let all = areas.reduce(CGRect.null) { $0.union($1) }
        let left = isLeft ? frame.minX + all.minX : frame.maxX - all.maxX
        bounds = all.isNull ? .null : CGRect(x: left, y: frame.midY - all.maxY, width: all.width, height: all.height).insetBy(dx: -1, dy: -1)
    }

    /// Whether a point of the screen is on something black.
    func contains(_ point: CGPoint) -> Bool {
        guard bounds.contains(point) else { return false }
        switch shape {
        case .notch(let outline):
            let across = point.x - frame.midX, down = frame.maxY - point.y, reach = Metrics.Island.reach
            return abs(across) <= outline.width / 2 + reach && down <= outline.depth(at: across) + reach && down >= -reach
        case .side(let areas, let isLeft):
            let at = CGPoint(x: isLeft ? point.x - frame.minX : frame.maxX - point.x, y: frame.midY - point.y)
            return areas.contains { $0.contains(at) }
        }
    }
}

/// Whether the pointer is on the island. The shape is worked out again only after `forget`, when the island, its window or
/// the screen changed.
struct IslandPointer {
    private var reach: IslandReach?
    private(set) var isInside = false

    mutating func forget() { reach = nil }

    /// True: the pointer went onto the black with this move; false: off it; nil: neither.
    mutating func move(to point: CGPoint, reach make: () -> IslandReach) -> Bool? {
        let reach = self.reach ?? make()
        self.reach = reach
        let isInside = reach.contains(point)
        guard isInside != self.isInside else { return nil }
        self.isInside = isInside
        return isInside
    }
}
