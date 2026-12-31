import SwiftUI

/// Voices being sorted: each bar gets its colour in turn, over and over.
public struct SortingPicture: View {
    private struct Bar: Identifiable { let id: Int, width: CGFloat, color: Color }
    private struct Row: Identifiable { let id: Int, bars: [Bar] }
    private static let rows: [Row] = [
        row(0, [40, 21, 48], [Palette.amber, Palette.white, Palette.green]),
        row(1, [31, 60, 26], [Palette.white, Palette.lilac, Palette.green]),
        row(2, [43, 62], [Palette.white, Palette.amber]),
        row(3, [31, 56, 22, 12], [Palette.amber, Palette.white, Palette.green, Palette.white]),
    ]

    private static func row(_ id: Int, _ widths: [CGFloat], _ colors: [Color]) -> Row {
        Row(id: id, bars: zip(widths, colors).enumerated().map { place, bar in Bar(id: id * 4 + place, width: bar.0, color: bar.1) })
    }

    public init() {}

    public var body: some View {
        EndlessView(round: 3) { part in
            VStack(alignment: .leading, spacing: Space.xs) {
                HStack(spacing: -Space.s) {
                    face(Palette.lilac)
                    face(Palette.amber)
                    face(Palette.green)
                }
                .padding(.bottom, Space.xs)
                ForEach(Self.rows) { row in
                    HStack(spacing: Space.xs) { ForEach(row.bars) { bar($0, part) } }
                }
            }
        }
        .frame(width: Metrics.stepPicture.width, height: Metrics.stepPicture.height).accessibilityHidden(true)
    }

    private func bar(_ bar: Bar, _ part: Double) -> some View {
        let isSorted = (part - Double(bar.id) / 20 + 1).truncatingRemainder(dividingBy: 1) < 0.7
        return Capsule().fill(isSorted ? bar.color : Palette.unsorted).frame(width: bar.width, height: Space.xs)
            .animation(.easeInOut(duration: Motion.recolour), value: isSorted)
    }

    private func face(_ color: Color) -> some View {
        // lint:allow edge-icon a mark on a face in a picture, no control
        Image(systemName: "person.fill").font(Typeface.symbol(9, .semibold)).foregroundStyle(Palette.onFace)
            .frame(width: Space.xl, height: Space.xl).background(color, in: .circle).overlay(Circle().strokeBorder(Palette.white))
    }
}
