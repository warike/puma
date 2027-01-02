import SwiftUI

/// What a group of things stands on.
public enum Surface: Equatable {
    case page, side, preview, card, quiet, warm
    /// The one card that stands out on a page, in green.
    case green
    /// A card over the page, with its shadow.
    case floating, bar, list, sheet
    /// The bar under the pointer: its edge a little darker, and lifted. While it is typed in: a ring.
    case pointedBar, typedBar
    /// A text that is still being written.
    case draft
    /// The system's own glass, for what floats over a page on the iPhone and the iPad. The one place glass is drawn.
    case glass(GlassTint)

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
        case .glass(let tint): tint.solid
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
        case .glass(let tint): tint.line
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
    @ViewBuilder public func surface(_ surface: Surface, radius: CGFloat = Metrics.cardRadius) -> some View {
        if case .glass = surface {
            self.surface(surface, in: RoundedRectangle(cornerRadius: radius))
        } else {
            edgeShape(RoundedRectangle(cornerRadius: radius)).background(surface.fill, in: .rect(cornerRadius: radius))
                .clipShape(.rect(cornerRadius: surface == .page || surface == .sheet ? radius : 0))
                .overlay(RoundedRectangle(cornerRadius: radius).strokeBorder(surface.line, style: surface.stroke))
                .castShadow(surface.shadow)
        }
    }

    /// A surface in a shape of its own: a circle, a capsule, a keyboard's top corners.
    @ViewBuilder public func surface(_ surface: Surface, in shape: some InsettableShape) -> some View {
        if case .glass(let tint) = surface {
            modifier(GlassGround(tint: tint, shape: shape))
        } else {
            edgeShape(shape).background(surface.fill, in: shape).overlay(shape.strokeBorder(surface.line, style: surface.stroke)).castShadow(surface.shadow)
        }
    }

    /// A whole pane in one colour, without corners; glass still goes through the glass.
    @ViewBuilder public func pane(_ surface: Surface) -> some View {
        if case .glass = surface { self.surface(surface, in: Rectangle()) } else { background(surface.fill) }
    }

    /// `color`: the scrim's, unless the shadow is the hard edge of something drawn on a ground of its own, as a key.
    func castShadow(_ shadow: Shadow, color: Color = Palette.scrim) -> some View {
        self.shadow(color: color.opacity(shadow.opacity), radius: shadow.radius, y: shadow.drop)
    }
}

/// What glass shows: the system's glass, answering a touch or not, or the solid ground in its place.
enum GlassLook: Equatable {
    case glass(answersTouch: Bool)
    case solid

    /// With Reduce Transparency on: the solid ground. A control's glass answers a touch only while motion is welcome.
    init(_ tint: GlassTint, isSolid: Bool, isStill: Bool) {
        self = isSolid ? .solid : .glass(answersTouch: tint.isLive && !isStill)
    }
}

/// The system's glass: the only `glassEffect` in the app.
private struct GlassGround<Outline: InsettableShape>: ViewModifier {
    let tint: GlassTint
    let shape: Outline
    @Environment(\.accessibilityReduceTransparency) private var isSolid
    @Environment(\.accessibilityReduceMotion) private var isStill

    func body(content: Content) -> some View {
        switch GlassLook(tint, isSolid: isSolid, isStill: isStill) {
        case .solid:
            content.edgeShape(shape).background(tint.solid, in: shape).overlay(shape.strokeBorder(tint.line, lineWidth: Metrics.hairline))
        case .glass(let answersTouch):
            content.edgeShape(shape).glassEffect((tint.tint.map { Glass.regular.tint($0) } ?? .regular).interactive(answersTouch), in: shape)
        }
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
