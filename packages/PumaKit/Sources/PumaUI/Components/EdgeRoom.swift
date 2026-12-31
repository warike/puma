import SwiftUI

/// How much room an icon keeps from the border of the shape it sits in.
public enum EdgeRoom {
    /// From the edge of `icon`, whose corners are `radius` round, to the nearest point of `border`. Below 0: it sticks
    /// out of the shape.
    public static func gap(_ icon: CGRect, radius: CGFloat, in border: Path) -> Double {
        let nearest = points(of: border).map { away($0, from: icon, radius: radius) }.min() ?? .infinity
        return border.contains(CGPoint(x: icon.midX, y: icon.midY)) ? nearest : -abs(nearest)
    }

    /// From a point to a rectangle with round corners, 0 or less inside it.
    private static func away(_ point: CGPoint, from box: CGRect, radius: CGFloat) -> Double {
        let round = min(radius, box.width / 2, box.height / 2)
        let across = abs(point.x - box.midX) - (box.width / 2 - round), down = abs(point.y - box.midY) - (box.height / 2 - round)
        return hypot(max(across, 0), max(down, 0)) + min(max(across, down), 0) - round
    }

    /// The border, a point at least every half point along it.
    private static func points(of border: Path) -> [CGPoint] {
        var points: [CGPoint] = [], start = CGPoint.zero, last = CGPoint.zero
        func run(to end: CGPoint, through point: (Double) -> CGPoint) {
            let steps = max(1, Int((hypot(end.x - last.x, end.y - last.y) * 2).rounded(.up)))
            for step in 1...steps { points.append(point(Double(step) / Double(steps))) }
            last = end
        }
        border.forEach { part in
            switch part {
            case .move(let to):
                start = to
                last = to
                points.append(to)
            case .line(let to): run(to: to) { [last] t in last + (to - last) * t }
            case .quadCurve(let to, let control):
                run(to: to) { [last] t in last * ((1 - t) * (1 - t)) + control * (2 * (1 - t) * t) + to * (t * t) }
            case .curve(let to, let first, let second):
                run(to: to) { [last] t in
                    let rest = 1 - t
                    return last * (rest * rest * rest) + first * (3 * rest * rest * t) + second * (3 * rest * t * t) + to * (t * t * t)
                }
            case .closeSubpath: run(to: start) { [last] t in last + (start - last) * t }
            }
        }
        return points
    }
}

extension CGPoint {
    fileprivate static func + (left: CGPoint, right: CGPoint) -> CGPoint { CGPoint(x: left.x + right.x, y: left.y + right.y) }
    fileprivate static func - (left: CGPoint, right: CGPoint) -> CGPoint { CGPoint(x: left.x - right.x, y: left.y - right.y) }
    fileprivate static func * (point: CGPoint, part: Double) -> CGPoint { CGPoint(x: point.x * part, y: point.y * part) }
}

/// What a walk through the app measures in one window: the shapes that hold icons, and the icons in them. The app
/// itself never makes one, so there nothing is measured.
@MainActor public final class EdgeProbe {
    /// An icon closer to its border than `Space.edge`.
    public struct Breach: Sendable {
        public let icon: String
        public let gap: Double
        /// Where the icon stands in its window, from the top left.
        public let frame: CGRect
    }

    fileprivate struct Icon {
        let name: String
        let frame: CGRect
        let radius: CGFloat
        let shape: UUID?
    }

    private var shapes: [UUID: Path] = [:]
    private var icons: [UUID: Icon] = [:]

    public init() {}

    /// Where the icon of this name stands in its window, from the top left.
    public func frame(of name: String) -> CGRect? { icons.values.first { $0.name == name }?.frame }

    fileprivate func place(_ id: UUID, shape: Path?) { shapes[id] = shape }
    fileprivate func place(_ id: UUID, icon: Icon?) { icons[id] = icon }

    /// `window`: the size of the window, whose corners are `corner` round: the border of an icon in no shape of its own.
    public func breaches(window: CGSize? = nil, corner: CGFloat = 0) -> [Breach] {
        let frame = window.map { Path(roundedRect: CGRect(origin: .zero, size: $0), cornerRadius: corner) }
        return icons.values.compactMap { icon in
            guard let border = icon.shape.flatMap({ shapes[$0] }) ?? frame else { return nil }
            let gap = EdgeRoom.gap(icon.frame, radius: icon.radius, in: border)
            return gap < Space.edge - 0.05 ? Breach(icon: icon.name, gap: gap, frame: icon.frame) : nil
        }
        .sorted { $0.gap < $1.gap }
    }
}

// Keys by hand, not `@Entry`: its macro comes with Xcode only, and the app also builds with the Command Line Tools.
private struct EdgeProbeKey: EnvironmentKey { static let defaultValue: EdgeProbe? = nil }
private struct EdgeShapeKey: EnvironmentKey { static let defaultValue: UUID? = nil }

extension EnvironmentValues {
    /// Set only by a walk through the app.
    public var edgeProbe: EdgeProbe? {
        get { self[EdgeProbeKey.self] }
        set { self[EdgeProbeKey.self] = newValue }
    }

    fileprivate var edgeShape: UUID? {
        get { self[EdgeShapeKey.self] }
        set { self[EdgeShapeKey.self] = newValue }
    }
}

extension View {
    /// The border that the icons in this view keep `Space.edge` from.
    func edgeShape(_ shape: some Shape) -> some View { modifier(EdgeShapeMark(shape: shape)) }

    /// An icon, or the light behind one, that keeps `Space.edge` from the border of the shape it sits in. `radius`: how
    /// round its corners are; a glyph is round. A button's own fill is the light behind its glyph: the fill keeps the room
    /// from the shape around it, and the glyph is not measured against the fill.
    func edgeIcon(_ name: String, radius: CGFloat = .infinity, isShown: Bool = true) -> some View {
        modifier(EdgeIconMark(name: name, radius: radius, isShown: isShown))
    }
}

/// Measures only while a walk asks: without a probe it is the view itself.
private struct EdgeShapeMark<Outline: Shape>: ViewModifier {
    let shape: Outline
    @Environment(\.edgeProbe) private var probe

    func body(content: Content) -> some View {
        if let probe { content.modifier(EdgeShapeReport(shape: shape, probe: probe)) } else { content }
    }
}

private struct EdgeShapeReport<Outline: Shape>: ViewModifier {
    let shape: Outline
    let probe: EdgeProbe
    @State private var id = UUID()
    @State private var frame = CGRect.zero

    func body(content: Content) -> some View {
        let border = shape.path(in: frame)
        content.environment(\.edgeShape, id)
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { frame = $0 }
            .onChange(of: border, initial: true) { probe.place(id, shape: border) }
            .onDisappear { probe.place(id, shape: nil) }
    }
}

private struct EdgeIconMark: ViewModifier {
    let name: String
    let radius: CGFloat
    let isShown: Bool
    @Environment(\.edgeProbe) private var probe

    func body(content: Content) -> some View {
        if let probe { content.modifier(EdgeIconReport(name: name, radius: radius, isShown: isShown, probe: probe)) } else { content }
    }
}

private struct EdgeIconReport: ViewModifier {
    let name: String
    let radius: CGFloat
    let isShown: Bool
    let probe: EdgeProbe
    @Environment(\.edgeShape) private var shape
    @State private var id = UUID()
    @State private var frame = CGRect.zero

    func body(content: Content) -> some View {
        let icon = isShown ? EdgeProbe.Icon(name: name, frame: frame, radius: radius, shape: shape) : nil
        content.onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { frame = $0 }
            .onChange(of: Key(name: name, frame: frame, isShown: isShown, shape: shape), initial: true) { probe.place(id, icon: icon) }
            .onDisappear { probe.place(id, icon: nil) }
    }

    private struct Key: Equatable {
        let name: String
        let frame: CGRect
        let isShown: Bool
        let shape: UUID?
    }
}
