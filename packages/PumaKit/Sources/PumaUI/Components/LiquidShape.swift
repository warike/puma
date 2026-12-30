import SwiftUI

/// The outline of the island: how wide and tall, how round its lower corners, and how far it flows out along the top edge.
public struct LiquidOutline: Equatable, Sendable {
    public let width: Double
    public let height: Double
    public let radius: Double
    public let flare: Double

    public init(width: Double, height: Double, radius: Double, flare: Double) {
        self.width = width
        self.height = height
        self.radius = radius
        self.flare = flare
    }

    var vector: SIMD4<Double> { SIMD4(width, height, radius, flare) }
}

/// Every measure of the outline hangs on its own spring, so the shape swings to a new form like a drop.
struct LiquidSpring: Equatable {
    // Width, height, radius, flare. The height is a little slacker, so the shape falls and hangs through.
    private static let stiffness = SIMD4<Double>(300, 250, 300, 300)
    private static let damping = SIMD4<Double>(24, 19, 24, 24)
    private static let longestStep = 0.004

    private(set) var now: SIMD4<Double>
    private(set) var speed = SIMD4<Double>.zero
    var target: SIMD4<Double>

    init(_ outline: LiquidOutline) {
        now = outline.vector
        target = outline.vector
    }

    var isSettled: Bool { now == target && speed == .zero }

    mutating func jump() {
        now = target
        speed = .zero
    }

    mutating func advance(by seconds: Double) {
        var left = min(seconds, 0.05)
        while left > 0 {
            let step = min(left, Self.longestStep)
            left -= step
            let pull: SIMD4<Double> = (target - now) * Self.stiffness
            let drag: SIMD4<Double> = speed * Self.damping
            let push: SIMD4<Double> = pull - drag
            speed += push * step
            now += speed * step
        }
        if isStill { jump() }
    }

    private var isStill: Bool {
        for part in 0..<4 {
            let away: Double = target[part] - now[part]
            guard abs(away) < 0.05, abs(speed[part]) < 0.5 else { return false }
        }
        return true
    }
}

/// One solid shape that flows out of the top edge of the screen.
struct LiquidShape: Shape {
    var spring: LiquidSpring

    func path(in rect: CGRect) -> Path {
        let half = max(spring.now[0], 1) / 2, height = max(spring.now[1], 1), flare = max(spring.now[3], 1)
        let radius = min(max(spring.now[2], 1), height / 2, half)
        // The bottom hangs through when it falls and the sides draw in: the pull of the speed.
        let hang = min(max(spring.speed[1] * 0.022, -7), 22) + min(max(-spring.speed[0] * 0.006, -4), 4)
        let pinch = min(max(spring.speed[1] * 0.006, -5), 5)
        let curve = 0.42, foot = half - radius, knee = height - radius
        let left = { (x: Double, y: Double) in CGPoint(x: rect.midX - x, y: rect.minY + y) }
        let right = { (x: Double, y: Double) in CGPoint(x: rect.midX + x, y: rect.minY + y) }

        var path = Path()
        path.move(to: left(half + flare, 0))
        path.addCurve(to: left(half, flare), control1: left(half + flare * curve, 0), control2: left(half, flare * curve))
        path.addCurve(to: left(half, knee), control1: left(half - pinch, flare + (knee - flare) * 0.4), control2: left(half - pinch, flare + (knee - flare) * 0.6))
        path.addCurve(to: left(foot, height), control1: left(half, height - radius * curve), control2: left(half - radius * (1 - curve), height))
        path.addCurve(to: left(0, height + hang), control1: left(foot * 0.62, height), control2: left(foot * 0.4, height + hang))
        path.addCurve(to: right(foot, height), control1: right(foot * 0.4, height + hang), control2: right(foot * 0.62, height))
        path.addCurve(to: right(half, knee), control1: right(half - radius * (1 - curve), height), control2: right(half, height - radius * curve))
        path.addCurve(to: right(half, flare), control1: right(half - pinch, flare + (knee - flare) * 0.6), control2: right(half - pinch, flare + (knee - flare) * 0.4))
        path.addCurve(to: right(half + flare, 0), control1: right(half, flare * curve), control2: right(half + flare * curve, 0))
        path.closeSubpath()
        return path
    }
}
