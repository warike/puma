import SwiftUI

/// What a group of things stands on.
public enum Surface {
    case page, side, preview, card, quiet, warm
    /// The one card that stands out on a page, in green.
    case green
    /// A card over the page, with its shadow.
    case floating, bar, list, sheet
    /// The bar under the pointer: its edge a little darker, and lifted. While it is typed in: a ring.
    case pointedBar, typedBar
    /// A text that is still being written.
    case draft

    var fill: Color {
        switch self {
        case .page: Palette.page
        case .side: Palette.side
        case .preview: Palette.preview
        case .quiet: Palette.edge
        case .warm: Palette.warm
        case .green: Palette.green
        case .card, .floating, .bar, .pointedBar, .typedBar, .sheet: Palette.card
        case .list: Palette.raised
        case .draft: .clear
        }
    }

    var line: Color {
        switch self {
        case .page, .card, .floating, .bar: Palette.edge
        case .list: Palette.raisedEdge
        case .pointedBar: Palette.faint
        case .typedBar: Palette.focus
        case .draft: Palette.dashed
        case .side, .preview, .quiet, .warm, .green, .sheet: .clear
        }
    }

    var shadow: Shadow {
        switch self {
        case .floating: .card
        case .bar: .bar
        case .pointedBar: .lifted
        case .typedBar: .card
        case .list: .list
        case .sheet: .sheet
        default: .none
        }
    }

    var stroke: StrokeStyle { StrokeStyle(lineWidth: self == .typedBar ? Metrics.focusLine : Metrics.hairline, dash: self == .draft ? [3, 2] : []) }
}

extension View {
    /// The fill, the line inside its edge, and the shadow of a surface.
    public func surface(_ surface: Surface, radius: CGFloat = Metrics.cardRadius) -> some View {
        edgeShape(RoundedRectangle(cornerRadius: radius)).background(surface.fill, in: .rect(cornerRadius: radius))
            .clipShape(.rect(cornerRadius: surface == .page || surface == .sheet ? radius : 0))
            .overlay(RoundedRectangle(cornerRadius: radius).strokeBorder(surface.line, style: surface.stroke))
            .castShadow(surface.shadow)
    }

    /// A whole pane in one colour, without corners.
    public func pane(_ surface: Surface) -> some View { background(surface.fill) }

    func castShadow(_ shadow: Shadow) -> some View {
        self.shadow(color: Palette.scrim.opacity(shadow.opacity), radius: shadow.radius, y: shadow.drop)
    }
}

/// The line between two groups.
public struct Hairline: View {
    public enum Direction { case across, down }
    private let direction: Direction
    private let isStrong: Bool

    public init(_ direction: Direction = .across, isStrong: Bool = false) {
        self.direction = direction
        self.isStrong = isStrong
    }

    public var body: some View {
        Rectangle().fill(isStrong ? Palette.ink : Palette.edge)
            .frame(width: direction == .down ? Metrics.hairline : nil, height: direction == .across ? Metrics.hairline : nil)
            .accessibilityHidden(true)
    }
}

/// Dims the page under a sheet; a click beside the sheet closes it when `close` is given.
public struct Scrim: View {
    private let close: (() -> Void)?
    public init(close: (() -> Void)? = nil) { self.close = close }

    public var body: some View {
        Palette.scrim.opacity(Opacity.scrim).contentShape(.rect).onTapGesture { close?() }.accessibilityHidden(true)
    }
}
