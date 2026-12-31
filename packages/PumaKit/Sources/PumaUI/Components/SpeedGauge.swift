import SwiftUI

/// Half a ring on a green card that fills as far as `value` is of `most`, with the number in its middle and what it
/// counts under it. It fills as it comes on the screen, the number counting with it.
public struct SpeedGauge: View {
    private let value: Int
    private let most: Int
    private let unit: String

    public init(_ value: Int, of most: Int, unit: String) {
        self.value = value
        self.most = most
        self.unit = unit
    }

    public var body: some View {
        CountUp(to: Double(value)) { now in
            ZStack(alignment: .bottom) {
                Arc().stroke(Palette.white.opacity(Opacity.shine), style: line)
                Arc().trim(from: 0, to: min(now / Double(max(most, 1)), 1)).stroke(Palette.hearing, style: line)
                VStack(spacing: 0) {
                    Text(Int(now.rounded()).formatted()).textStyle(.bigFigure, .onGreen).steadyNumbers()
                    Text(unit).textStyle(.body, .onGreenSoft)
                }
            }
        }
        .frame(height: Metrics.gauge).frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore).accessibilityLabel("\(value) \(unit)")
    }

    private var line: StrokeStyle { StrokeStyle(lineWidth: Metrics.gaugeLine, lineCap: .round) }
}

/// The upper half of a circle as large as fits its area, round caps and all, from the left over the top to the right.
private struct Arc: Shape {
    func path(in area: CGRect) -> Path {
        let inset = Metrics.gaugeLine / 2, radius = max(min(area.width / 2 - inset, area.height - 2 * inset), 0)
        var path = Path()
        path.addArc(center: CGPoint(x: area.midX, y: area.minY + inset + radius), radius: radius, startAngle: .degrees(180), endAngle: .degrees(0),
                    clockwise: false)
        return path
    }
}
