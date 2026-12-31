import SwiftUI

/// Puma's own line drawings, in the soft ink of the page. Nothing in them moves.
public struct LineDrawing: View {
    public enum Subject { case pages, mountain }
    private let subject: Subject

    public init(_ subject: Subject) { self.subject = subject }

    public var body: some View {
        ZStack {
            switch subject {
            case .pages:
                PageStack(isBehind: true).stroke(Palette.soft, style: line)
                PageStack(isBehind: false).fill(Palette.card)
                PageStack(isBehind: false).stroke(Palette.soft, style: line)
            case .mountain:
                // As square as the mark it is drawn from.
                ZStack {
                    Mountain().stroke(Palette.soft, style: line)
                    Trail().stroke(Palette.soft, style: StrokeStyle(lineWidth: Metrics.drawingLine, lineCap: .round, dash: [3, 4]))
                }
                .aspectRatio(1, contentMode: .fit)
            }
        }
        .frame(width: Metrics.drawing.width, height: Metrics.drawing.height).accessibilityHidden(true)
    }

    private var line: StrokeStyle { StrokeStyle(lineWidth: Metrics.drawingLine, lineCap: .round, lineJoin: .round) }
}

/// Two sheets, one a little behind the other; the front one has three lines of writing.
private struct PageStack: Shape {
    let isBehind: Bool

    func path(in area: CGRect) -> Path {
        let size = CGSize(width: area.width * 0.66, height: area.height * 0.72), shift = isBehind ? 0 : area.width * 0.1
        let sheet = CGRect(origin: CGPoint(x: area.minX + area.width * 0.12 + shift, y: area.minY + area.height * 0.06 + shift), size: size)
        var path = Path(roundedRect: sheet, cornerRadius: Metrics.dayRadius)
        guard !isBehind else { return path }
        for (line, length) in [(0.3, 0.66), (0.5, 0.66), (0.7, 0.4)] {
            let y = sheet.minY + sheet.height * line
            path.move(to: CGPoint(x: sheet.minX + sheet.width * 0.18, y: y))
            path.addLine(to: CGPoint(x: sheet.minX + sheet.width * (0.18 + length), y: y))
        }
        return path
    }
}

/// The way up the mountain of Puma's mark, from its foot to near the top.
private struct Trail: Shape {
    func path(in area: CGRect) -> Path {
        let at = { (x: Double, y: Double) in CGPoint(x: area.minX + x * area.width, y: area.minY + y * area.height) }
        var path = Path()
        path.move(to: at(0.12, 0.95))
        path.addCurve(to: at(0.42, 0.55), control1: at(0.28, 0.88), control2: at(0.34, 0.62))
        path.addCurve(to: at(0.3, 0.2), control1: at(0.5, 0.48), control2: at(0.36, 0.3))
        return path
    }
}
