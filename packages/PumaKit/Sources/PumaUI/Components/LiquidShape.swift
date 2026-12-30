import SwiftUI

/// The outline of the island: a soft hat that hangs from the top edge of the screen, with a bump at what is pointed at.
public struct LiquidOutline: Equatable, Sendable {
    /// Between the middles of its two sides.
    public let width: Double
    public let depth: Double
    /// How gently the sides run out along the edge.
    public let softness: Double
    /// How wide the things in it may be.
    public let content: Double
    public let bump: Double
    /// Where the bump is, from the middle.
    public let bumpAt: Double

    public init(width: Double, depth: Double, softness: Double, content: Double, bump: Double = 0, bumpAt: Double = 0) {
        self.width = width
        self.depth = depth
        self.softness = softness
        self.content = content
        self.bump = bump
        self.bumpAt = bumpAt
    }

    var vector: SIMD8<Double> { SIMD8(width / 2, depth, softness, bump, bumpAt, bump > 0 ? 1 : 0, 0, 0) }
    /// How deep it hangs so far from its middle.
    public func depth(at across: Double) -> Double { LiquidSpring(self).depth(at: across) }
}

/// Every measure of the outline hangs on its own spring, so the shape swings to a new form like a drop. It opens with a
/// swing and shuts at once.
struct LiquidSpring: Equatable {
    /// How stiff and how damped: half the width, depth, softness, the bump, its place, and how far it is open.
    private struct Feel {
        let stiffness: SIMD8<Double>
        let damping: SIMD8<Double>
    }
    private static let opening = Feel(stiffness: SIMD8(270, 230, 300, 240, 190, 170, 1, 1), damping: SIMD8(24, 19, 30, 20, 21, 21, 2, 2))
    private static let shutting = Feel(stiffness: SIMD8(1_100, 1_100, 1_100, 1_400, 1_100, 900, 1, 1), damping: SIMD8(62, 62, 62, 72, 62, 58, 2, 2))
    private static let longestStep = 0.004
    private static let bumpWidth = 36.0
    private static let fullBump = 30.0

    private(set) var now: SIMD8<Double>
    private(set) var speed = SIMD8<Double>.zero
    private(set) var target: SIMD8<Double>
    private var isShutting = false

    init(_ outline: LiquidOutline) {
        now = outline.vector
        target = outline.vector
    }

    var isSettled: Bool { now == target && speed == .zero }
    /// From 0, the icons rest beside the camera, to 1, they stand in a row under it.
    var openness: Double { now[5] }

    mutating func aim(at outline: LiquidOutline) {
        let next = outline.vector
        isShutting = next[1] + next[3] < now[1] + now[3]
        // A bump that begins, begins where it is wanted. One that goes, goes where it is.
        if now[3] < 1 { now[4] = next[4] }
        target = next
        if next[3] == 0 { target[4] = now[4] }
    }

    mutating func jump() {
        now = target
        speed = .zero
    }

    mutating func advance(by seconds: Double) {
        let feel = isShutting ? Self.shutting : Self.opening
        var left = min(seconds, 0.05)
        while left > 0 {
            let step = min(left, Self.longestStep)
            left -= step
            let pull: SIMD8<Double> = (target - now) * feel.stiffness
            let drag: SIMD8<Double> = speed * feel.damping
            let push: SIMD8<Double> = pull - drag
            speed += push * step
            now += speed * step
        }
        if isStill { jump() }
    }

    private var isStill: Bool {
        for part in 0..<6 {
            let away: Double = target[part] - now[part]
            guard abs(away) < 0.05, abs(speed[part]) < 0.5 else { return false }
        }
        return true
    }

    /// Soft sides, a floor that rises a little away from the middle, and the bump, which drags its tail when it moves.
    func depth(at across: Double) -> Double {
        let half = max(now[0], 1), soft = max(now[2], 3)
        let sides: Double = Self.rise((across + half) / soft) - Self.rise((across - half) / soft)
        let away: Double = min(1, (across / half) * (across / half))
        let floor: Double = now[1] * sides * (1 - 0.05 * away * bumpPart)
        return max(0, floor + now[3] * nearness(to: across))
    }

    /// 1 where the bump is, less further away.
    private func nearness(to across: Double) -> Double {
        let tail: Double = min(max(speed[4] * 0.035, -14), 14), from: Double = across - now[4]
        let wide: Double = from < 0 ? Self.bumpWidth + tail : Self.bumpWidth - tail
        return exp(-from * from / (2 * wide * wide))
    }

    private static func rise(_ x: Double) -> Double { 1 / (1 + exp(-x)) }
    private var bumpPart: Double { min(max(now[3] / Self.fullBump, 0), 1) }

    /// How much an icon at this place is the one pointed at.
    func focus(at across: Double) -> Double {
        let near: Double = (across - now[4]) / 22
        return exp(-near * near / 2) * bumpPart * min(max(openness, 0), 1)
    }
}

/// One solid shape that flows out of the top edge of the screen.
struct LiquidShape: Shape {
    var spring: LiquidSpring
    private static let step = 2.0

    func path(in rect: CGRect) -> Path {
        let middle = rect.width / 2
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        for across in stride(from: -middle, through: middle, by: Self.step) {
            path.addLine(to: CGPoint(x: rect.midX + across, y: rect.minY + spring.depth(at: across)))
        }
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.closeSubpath()
        return path
    }
}
