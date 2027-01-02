import SwiftUI

/// The mountain of Warike: Puma's mark, the same as in `apps/macos/Icon/Puma.svg`.
public struct BrandMark: View {
    private let ink: Color

    /// `ink`: the colour of its line, as the button it stands on asks.
    public init(ink: Color = Palette.ink) { self.ink = ink }

    public var body: some View {
        Mountain().stroke(ink, style: StrokeStyle(lineWidth: Metrics.brand * Mountain.line, lineCap: .round, lineJoin: .round))
            .frame(width: Metrics.brand, height: Metrics.brand).accessibilityHidden(true)
    }
}

/// Drawn in a square of 20 by 20.
struct Mountain: Shape {
    static let line: CGFloat = 2.25 / 20
    private static let points = [(6, 1), (10, 9), (15, 4), (20, 19), (0, 19)].map { CGPoint(x: Double($0) / 20, y: Double($1) / 20) }

    func path(in area: CGRect) -> Path {
        var path = Path()
        path.addLines(Self.points.map { CGPoint(x: area.minX + $0.x * area.width, y: area.minY + $0.y * area.height) })
        path.closeSubpath()
        return path
    }
}
