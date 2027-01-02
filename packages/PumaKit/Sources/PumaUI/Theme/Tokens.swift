import SwiftUI

/// Room between things.
public enum Space {
    public static let xxs: CGFloat = 2
    public static let xs: CGFloat = 4
    public static let s: CGFloat = 8
    public static let m: CGFloat = 12
    public static let l: CGFloat = 16
    public static let xl: CGFloat = 24
    public static let xxl: CGFloat = 32
    /// A page's own margin.
    public static let page: CGFloat = 28
    /// Room under a list that something floats over.
    public static let underBar: CGFloat = 90
    /// Clear of the window's own three buttons.
    public static let windowButtons: CGFloat = 84
    /// The least room between an icon, or the light behind it, and the border of the shape it sits in: a curve, a corner
    /// or a capsule.
    public static let edge: CGFloat = 8
}

public enum Opacity {
    public static let pressed = 0.7
    public static let quiet = 0.5
    /// An icon that is not pointed at.
    public static let resting = 0.68
    public static let scrim = 0.4
    public static let shine = 0.2
    /// How much smaller each toast behind the front one stands.
    public static let toastShrink = 0.05
    public static let spinner = 0.3
    /// A day of the grid with a note, and with two or three.
    public static let someNotes = 0.3
    public static let moreNotes = 0.6
    /// The recording sheet's ground where the words stand, and the share of its height at each end where it thins to glass.
    public static let solidSheet = 0.94
    public static let sheetRim = 0.06
}

public enum Motion {
    public static let appear = 0.18
    public static let wait = 0.08
    public static let leave = 0.07
    /// The notch's opening feel: a spring with a little overshoot that settles in about 0.4 s. Closing is `leave`.
    public static let swing = Animation.interpolatingSpring(stiffness: 240, damping: 20)
    /// Between one button of the pill and the next as they grow out of the mark.
    public static let stagger = 0.03
    /// A name of the pill going to the next button, its words and its label as one: quicker than anything that comes.
    public static let hop = 0.12
    public static let recolour = 0.3
    /// One run of the light over what is still being made.
    public static let shimmer = 1.8
    public static let turn = 2.4
    public static let spin = 0.8
    public static let frame = 1.0 / 30
    /// The numbers of Insights counting up as the page opens.
    public static let count = 0.9

    /// How a selection moves to its new row: with the swing, or at once for someone who asked for less motion.
    public static func slide(isStill: Bool) -> Animation? { isStill ? nil : swing }
    /// How the name of the pill goes to the next button: in `hop`, or at once for someone who asked for less motion.
    public static func step(isStill: Bool) -> Animation? { isStill ? nil : .easeOut(duration: hop) }
    /// How a control takes its new look when it is pointed at or clicked into: softly, or at once for less motion.
    public static func fade(isStill: Bool) -> Animation? { isStill ? nil : .easeOut(duration: appear) }
}

/// How long Puma waits for work it cannot see the end of.
public enum Patience {
    /// A summary of the longest meeting is written well within this; a writer still busy then has stopped answering.
    public static let summary = Duration.seconds(600)
}

/// Radius and drop of a shadow.
public struct Shadow: Sendable {
    let opacity: Double
    let radius: CGFloat
    let drop: CGFloat

    public static let none = Shadow(opacity: 0, radius: 0, drop: 0)
    public static let bar = Shadow(opacity: 0.05, radius: 6, drop: 3)
    /// A bar under the pointer, a little higher.
    public static let lifted = Shadow(opacity: 0.08, radius: 8, drop: 4)
    /// The hard edge under a key of the letter keyboard, as the system's keys have.
    public static let key = Shadow(opacity: 0.3, radius: 0, drop: 1)
    public static let list = Shadow(opacity: 0.12, radius: 8, drop: 4)
    public static let card = Shadow(opacity: 0.1, radius: 12, drop: 4)
    public static let toast = Shadow(opacity: 0.14, radius: 16, drop: 6)
    public static let sheet = Shadow(opacity: 0.28, radius: 22, drop: 9)
}
