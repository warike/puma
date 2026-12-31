import SwiftUI

/// How something comes in: with the notch's feel. It goes at once, in `Motion.leave`. For someone who asked for less
/// motion every one of them only fades.
public enum Arrival: Equatable, Sendable {
    /// The notch's: out of a short blur, a few points down, after `Motion.wait`. Cards, tips, pages.
    case veil
    /// A sheet: from a little smaller and lower, into place with the swing.
    case rise
    /// A button of the pill, out of the mark, `Motion.stagger` after the one above it.
    case grow(place: Int)
    /// The mark, which swells into the buttons as they come.
    case swell
    /// A label, out from behind the button it names.
    case behind
    /// Comes and goes as it is: the dim under a sheet, and what changes in the pill.
    case fade

    /// How it looks when it is away (`isIn` false) or in place.
    func look(isIn: Bool, isStill: Bool) -> ArrivalLook {
        if isIn { return .shown }
        if isStill { return .gone }
        return switch self {
        case .veil: ArrivalLook(blur: Space.xs, down: -Space.xs)
        case .rise: ArrivalLook(scale: ArrivalLook.sheet, down: ArrivalLook.sheetDrop)
        case .grow: ArrivalLook(scale: ArrivalLook.seed)
        case .swell: ArrivalLook(scale: ArrivalLook.swollen)
        case .behind: ArrivalLook(blur: Space.xs, scale: ArrivalLook.label, along: -ArrivalLook.labelTravel)
        case .fade: .gone
        }
    }

    /// How long after the change it starts to come.
    var delay: Double {
        switch self {
        case .veil, .behind: Motion.wait
        case .grow(let place): Double(place) * Motion.stagger
        case .rise, .swell, .fade: 0
        }
    }

    /// Everything goes the same way: at once.
    var leaves: Double { Motion.leave }

    private var comes: Animation {
        switch self {
        case .veil: .easeOut(duration: Motion.appear).delay(delay)
        case .rise, .grow, .behind: Motion.swing.delay(delay)
        // The mark comes back as the buttons shut: at once too.
        case .swell: .easeOut(duration: Motion.leave)
        case .fade: .easeOut(duration: Motion.appear)
        }
    }

    @MainActor var transition: AnyTransition {
        let change = AnyTransition(ArrivalTransition(arrival: self))
        return .asymmetric(insertion: change.animation(comes), removal: change.animation(.easeOut(duration: leaves)))
    }
}

/// What an arrival changes, away from its place.
struct ArrivalLook: Equatable {
    var opacity = 0.0
    var blur: CGFloat = 0
    var scale = CGSize(width: 1, height: 1)
    /// Toward the leading side; less than 0 is back toward what it stands beside.
    var along: CGFloat = 0
    var down: CGFloat = 0

    static let shown = ArrivalLook(opacity: 1)
    static let gone = ArrivalLook()

    static let sheet = CGSize(width: 0.965, height: 0.965)
    static let sheetDrop: CGFloat = 14
    static let seed = CGSize(width: 0.35, height: 0.8)
    static let swollen = CGSize(width: 3.6, height: 2.4)
    static let label = CGSize(width: 0.96, height: 0.96)
    static let labelTravel: CGFloat = 14
}

private struct ArrivalTransition: Transition {
    let arrival: Arrival

    func body(content: Content, phase: TransitionPhase) -> some View {
        content.modifier(ArrivalEffect(arrival: arrival, isIn: phase.isIdentity))
    }
}

private struct ArrivalEffect: ViewModifier {
    let arrival: Arrival
    let isIn: Bool
    @Environment(\.accessibilityReduceMotion) private var isStill

    func body(content: Content) -> some View {
        let look = arrival.look(isIn: isIn, isStill: isStill)
        // Padding, not an offset: it follows the side the pill stands at.
        content.padding(.leading, look.along).scaleEffect(look.scale).blur(radius: look.blur).offset(y: look.down).opacity(look.opacity)
    }
}

extension View {
    /// Comes in the way `arrival` says when it appears, and goes at once.
    public func arrives(_ arrival: Arrival) -> some View { transition(arrival.transition) }
}
