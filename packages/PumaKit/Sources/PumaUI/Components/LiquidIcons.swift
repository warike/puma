import SwiftUI

/// Something to start from the island.
public struct LiquidIcon: Identifiable {
    /// Where it is while nothing is pointed at.
    public enum Rest { case left, right, behindCamera }

    public let id: Int
    let symbol: String
    let name: String
    let rest: Rest
    let act: () -> Void

    /// `place`: from 0, the first in the row.
    public init(_ place: Int, _ symbol: String, _ name: String, rest: Rest, act: @escaping () -> Void) {
        id = place
        self.symbol = symbol
        self.name = name
        self.rest = rest
        self.act = act
    }
}

/// Where the icons of the open row stand.
public enum LiquidRow {
    /// From the middle.
    public static func place(of icon: Int, in count: Int) -> Double { (Double(icon) - Double(count - 1) / 2) * Metrics.Island.iconGap }

    /// The icon nearest to a point so far from the middle.
    public static func icon(at across: Double, in count: Int) -> Int {
        min(max(Int((across / Metrics.Island.iconGap + Double(count - 1) / 2).rounded()), 0), count - 1)
    }
}

/// Where an icon stands at this moment of the springs, and how it looks there.
struct LiquidPlace {
    /// From the middle.
    let across: Double
    /// From its place in the open row: up at rest, down into the bump.
    let rise: Double, drop: Double
    let size: Double
    /// How much it is the one pointed at.
    let focus: Double
    let shown: Double

    init(_ icon: Int, of count: Int, rest: LiquidIcon.Rest, in spring: LiquidSpring) {
        let open = spring.openness, stand = LiquidRow.place(of: icon, in: count), isHidden = rest == .behindCamera
        focus = spring.focus(at: stand)
        shown = isHidden ? min(max((open - 0.25) / 0.6, 0), 1) : 1
        size = Self.between(isHidden ? 0.3 : 0.8, 1, open) + 0.2 * focus
        let away: Double = switch rest {
        case .left: -Metrics.Island.iconRest
        case .right: Metrics.Island.iconRest
        case .behindCamera: stand * 0.7
        }
        across = Self.between(away, stand, open)
        rise = Self.between(-Metrics.Island.iconRise, 0, open)
        drop = Metrics.Island.iconDrop * focus
    }

    /// The room of its glyph, from the top of the shape and its middle.
    var box: CGRect {
        let box = Metrics.Island.iconBox, middle = Metrics.Island.iconTop + Metrics.Island.iconHeight / 2 + rise + drop
        return CGRect(x: across - box.width * size / 2, y: middle - box.height * size / 2, width: box.width * size, height: box.height * size)
    }

    private static func between(_ from: Double, _ to: Double, _ part: Double) -> Double { from + (to - from) * part }
}

/// The icons, on their way between rest and the open row. The one pointed at sinks into the bump, under its name.
struct LiquidIcons: View {
    let icons: [LiquidIcon]
    let spring: LiquidSpring

    var body: some View {
        ZStack(alignment: .top) { ForEach(icons) { icon($0) } }.padding(.top, Metrics.Island.iconTop)
    }

    private func icon(_ icon: LiquidIcon) -> some View {
        let place = LiquidPlace(icon.id, of: icons.count, rest: icon.rest, in: spring), focus = place.focus
        return Button(action: icon.act) {
            ZStack(alignment: .top) {
                Text(icon.name).font(Typeface.smallStrong).fixedSize().opacity(max(0, focus * 2 - 1))
                Image(systemName: icon.symbol).font(Typeface.symbol(17)).edgeIcon(icon.symbol, isShown: place.shown > 0.5).scaleEffect(place.size)
                    .frame(height: Metrics.Island.iconHeight).offset(y: place.drop)
            }
            .foregroundStyle(Palette.Island.ink.opacity(Opacity.resting + (1 - Opacity.resting) * focus))
            .frame(width: Metrics.Island.iconGap, height: Metrics.Island.iconHeight + Metrics.Island.iconDrop, alignment: .top).contentShape(.rect)
        }
        .buttonStyle(.plain).accessibilityLabel(icon.name).opacity(place.shown).allowsHitTesting(place.shown > 0.5)
        .offset(x: place.across, y: place.rise)
    }
}
