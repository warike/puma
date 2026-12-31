import SwiftUI

/// Motion without an end. It holds still when the person asked for less motion.
struct EndlessView<Content: View>: View {
    /// How long one round takes.
    let round: Double
    var isOn = true
    /// Gets how far the round is, 0 to 1.
    @ViewBuilder let content: (Double) -> Content
    @Environment(\.accessibilityReduceMotion) private var isStill

    var body: some View {
        if isOn, !isStill {
            TimelineView(.animation(minimumInterval: Motion.frame)) { time in
                content(time.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: round) / round)
            }
        } else { content(0) }
    }
}

/// A band of light that runs over what is still being made.
struct Shimmer: ViewModifier {
    let isOn: Bool

    func body(content: Content) -> some View {
        if isOn {
            EndlessView(round: Motion.shimmer) { part in
                let middle = part * 2.4 - 0.7
                content.mask(LinearGradient(colors: [.black, .black.opacity(Opacity.shine), .black],
                                            startPoint: UnitPoint(x: middle - 0.35, y: 0.5), endPoint: UnitPoint(x: middle + 0.35, y: 0.5)))
            }
        } else { content }
    }
}

extension View {
    public func shimmer(_ isOn: Bool = true) -> some View { modifier(Shimmer(isOn: isOn)) }
}

/// The star before a summary; it turns while one is written.
public struct TurningStar: View {
    private let isTurning: Bool
    public init(isTurning: Bool) { self.isTurning = isTurning }

    public var body: some View {
        EndlessView(round: Motion.turn, isOn: isTurning) { part in
            Image(systemName: "sparkle").font(Typeface.symbol(11, .bold)).edgeIcon("Summary").rotationEffect(.degrees(part * 360))
        }
    }
}

/// A ring that turns while the app works on something.
public struct Spinner: View {
    public init() {}

    public var body: some View {
        let line = StrokeStyle(lineWidth: Metrics.Island.spinnerLine, lineCap: .round)
        EndlessView(round: Motion.spin) { part in
            Circle().stroke(Palette.Island.ink.opacity(Opacity.spinner), style: line)
                .overlay(Circle().trim(from: 0, to: 0.25).stroke(Palette.Island.ink, style: line).rotationEffect(.degrees(part * 360)))
                .frame(width: Metrics.Island.spinner, height: Metrics.Island.spinner)
        }
        .accessibilityLabel("Working")
    }
}

/// The shape of a text to come.
public struct WaitingLines: View {
    private struct Line: Identifiable { let id: Int, part: CGFloat }
    private static let lines = [1, 0.92, 0.6, 0.35, 0.95, 0.8].enumerated().map { Line(id: $0, part: $1) }

    public init() {}

    public var body: some View {
        VStack(alignment: .leading, spacing: Space.l) {
            ForEach(Self.lines) { line in
                Capsule().fill(Palette.edge).frame(height: Space.s).containerRelativeFrame(.horizontal, alignment: .leading) { width, _ in width * line.part * 0.8 }
            }
        }
        .accessibilityHidden(true)
    }
}
