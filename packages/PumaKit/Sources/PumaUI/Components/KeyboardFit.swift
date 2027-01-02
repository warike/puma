import SwiftUI

/// How big the letter keyboard is where it shows: an iPhone held upright, an iPhone on its side, an iPad.
public enum KeyboardFit: Sendable, Equatable {
    case phone, phoneWide, pad

    #if !os(macOS)
    /// From the size classes the keyboard is shown in: a short screen is a phone on its side, a wide one an iPad.
    public init(horizontal: UserInterfaceSizeClass?, vertical: UserInterfaceSizeClass?) {
        self = vertical == .compact ? .phoneWide : horizontal == .regular ? .pad : .phone
    }
    #endif

    /// The whole keyboard, the same idle and while it listens.
    public var height: CGFloat {
        switch self {
        case .phone: Metrics.Keys.keyboard
        case .phoneWide: Metrics.Keys.keyboardWide
        case .pad: Metrics.Keys.keyboardPad
        }
    }

    var bar: CGFloat {
        switch self {
        case .phone: Metrics.Keys.bar
        case .phoneWide: Metrics.Keys.barWide
        case .pad: Metrics.Keys.barPad
        }
    }

    var key: CGFloat {
        switch self {
        case .phone: Metrics.Keys.letter
        case .phoneWide: Metrics.Keys.letterWide
        case .pad: Metrics.Keys.letterPad
        }
    }

    /// The round buttons of the bar: the microphone, and the ✕ and ✓ while it listens.
    var dot: Metrics.Dot {
        switch self {
        case .phone: .key
        case .phoneWide: .keyWide
        case .pad: .keyPad
        }
    }

    /// The round buttons of the bar keep their size from this text size on, as the system's keys do, so they stay in
    /// the bar and off the keys.
    static let largestBar = DynamicTypeSize.large

    /// Between two rows of keys, and two keys of a row.
    var gap: CGFloat { self == .phoneWide ? Space.s : Space.m }
    var letterFont: Font { self == .pad ? Typeface.letterPad : Typeface.letter }
}

// A key by hand, not `@Entry`: its macro comes with Xcode only, and the app also builds with the Command Line Tools.
private struct KeyboardFitKey: EnvironmentKey { static let defaultValue = KeyboardFit.phone }

extension EnvironmentValues {
    /// The size of the letter keyboard the keys and the listening pane stand in, set by `LetterKeyboard`.
    var keyboardFit: KeyboardFit {
        get { self[KeyboardFitKey.self] }
        set { self[KeyboardFitKey.self] = newValue }
    }
}
