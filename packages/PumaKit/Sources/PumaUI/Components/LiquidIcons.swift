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

/// The icons, on their way between rest and the open row. The one pointed at sinks into the bump, under its name.
struct LiquidIcons: View {
    let icons: [LiquidIcon]
    let spring: LiquidSpring

    var body: some View {
        ZStack(alignment: .top) { ForEach(icons) { icon($0) } }.padding(.top, Metrics.Island.iconTop)
    }

    private func icon(_ icon: LiquidIcon) -> some View {
        let open = spring.openness, stand = LiquidRow.place(of: icon.id, in: icons.count), focus = spring.focus(at: stand)
        let isHidden = icon.rest == .behindCamera, shown: Double = isHidden ? min(max((open - 0.25) / 0.6, 0), 1) : 1
        let size: Double = between(isHidden ? 0.3 : 0.8, 1, open) + 0.2 * focus
        return Button(action: icon.act) {
            ZStack(alignment: .top) {
                Text(icon.name).font(Typeface.smallStrong).fixedSize().opacity(max(0, focus * 2 - 1))
                Image(systemName: icon.symbol).font(Typeface.symbol(17)).scaleEffect(size).frame(height: Metrics.Island.iconHeight)
                    .offset(y: Metrics.Island.iconDrop * focus)
            }
            .foregroundStyle(Palette.Island.ink.opacity(between(Opacity.resting, 1, focus)))
            .frame(width: Metrics.Island.iconGap, height: Metrics.Island.iconHeight + Metrics.Island.iconDrop, alignment: .top).contentShape(.rect)
        }
        .buttonStyle(.plain).accessibilityLabel(icon.name).opacity(shown).allowsHitTesting(shown > 0.5)
        .offset(x: between(rest(icon.rest, stand), stand, open), y: between(-Metrics.Island.iconRise, 0, open))
    }

    private func rest(_ rest: LiquidIcon.Rest, _ stand: Double) -> Double {
        switch rest {
        case .left: -Metrics.Island.iconRest
        case .right: Metrics.Island.iconRest
        case .behindCamera: stand * 0.7
        }
    }

    private func between(_ from: Double, _ to: Double, _ part: Double) -> Double { from + (to - from) * part }
}
