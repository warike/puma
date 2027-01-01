import PumaCore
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

    /// Between two rows of keys, and two keys of a row.
    var gap: CGFloat { self == .phoneWide ? Space.s : Space.m }
    var letterFont: Font { self == .pad ? Typeface.letterPad : Typeface.letter }
}

extension EnvironmentValues {
    @Entry var keyboardFit = KeyboardFit.phone
}

/// The letters, shift, delete, `123`, the space with "Puma" on it, and return, in the rows of the system's keyboard. It
/// keeps which keys show itself, in a `KeyPlane`. It takes its size from the `LetterKeyboard` it stands in.
public struct LetterKeys: View {
    /// A key that types no letter.
    public enum Act: Sendable { case delete, space, newLine, nextKeyboard }
    private struct Place: Identifiable { let id: Int, letter: String }

    private let showsGlobe: Bool
    private let type: (String) -> Void
    private let act: (Act) -> Void
    @State private var plane = KeyPlane.capitals
    @Environment(\.keyboardFit) private var fit

    /// `showsGlobe`: where iOS draws no globe of its own under the keyboard, it stands beside `123`.
    public init(showsGlobe: Bool, type: @escaping (String) -> Void, act: @escaping (Act) -> Void) {
        self.showsGlobe = showsGlobe
        self.type = type
        self.act = act
    }

    private func places(_ row: Int) -> [Place] { plane.rows[row].enumerated().map { Place(id: row * 100 + $0, letter: $1) } }

    public var body: some View {
        let third = places(2)
        VStack(spacing: 0) {
            row { ForEach(places(0)) { letter($0.letter) } }
            row(inset: 0.5) { ForEach(places(1)) { letter($0.letter) } }
            row {
                shift.keyUnits(1.5)
                // The keys between shift and delete share their room, so a row of five figures lines up with seven letters.
                ForEach(third) { letter($0.letter).keyUnits(7 / Double(third.count)) }
                LetterKey(symbol: "delete.left", name: "Delete", isSpecial: true) { act(.delete) }.keyUnits(1.5)
            }
            row {
                LetterKey(word: plane.isLetters ? "123" : "ABC", name: plane.isLetters ? "Numbers" : "Letters") { plane = plane.after(.flip) }
                    .keyUnits(showsGlobe ? 1.25 : 2.5)
                if showsGlobe { LetterKey(symbol: "globe", name: "Next keyboard", isSpecial: true) { act(.nextKeyboard) }.keyUnits(1.25) }
                LetterKey(word: "Puma", name: "Space", isSpecial: false) { act(.space) }.keyUnits(5)
                LetterKey(symbol: "return", name: "Return", isSpecial: true) { act(.newLine) }.keyUnits(2.5)
            }
        }
    }

    private func row(inset: Double = 0, @ViewBuilder keys: () -> some View) -> some View {
        KeyRow(inset: inset).callAsFunction(keys).frame(height: fit.key + fit.gap)
    }

    @ViewBuilder private var shift: some View {
        if plane.isLetters {
            LetterKey(symbol: plane == .capitals ? "shift.fill" : "shift", name: "Shift", isSpecial: true) { plane = plane.after(.shift) }
                .accessibilityAddTraits(plane == .capitals ? .isSelected : [])
        } else {
            LetterKey(word: plane == .figures ? "#+=" : "123", name: plane == .figures ? "Symbols" : "Numbers") { plane = plane.after(.shift) }
        }
    }

    private func letter(_ letter: String) -> some View {
        LetterKey(letter: letter) {
            type(letter)
            plane = plane.after(.letter)
        }
    }
}

/// One key: a letter, a word or a glyph on the key's fill, with the hard edge under it the system's keys have. A press
/// counts on the whole of its place in the row, the room around the key too, as on the system's keyboard.
public struct LetterKey: View {
    private enum Face { case letter(String), word(String), symbol(String) }
    private let face: Face
    private let name: String
    private let isSpecial: Bool
    private let act: () -> Void
    @Environment(\.keyboardFit) private var fit

    public init(letter: String, act: @escaping () -> Void) {
        (face, name, isSpecial, self.act) = (.letter(letter), letter, false, act)
    }

    /// `isSpecial`: in the darker fill of the keys that type no letter.
    public init(word: String, name: String, isSpecial: Bool = true, act: @escaping () -> Void) {
        (face, self.name, self.isSpecial, self.act) = (.word(word), name, isSpecial, act)
    }

    public init(symbol: String, name: String, isSpecial: Bool, act: @escaping () -> Void) {
        (face, self.name, self.isSpecial, self.act) = (.symbol(symbol), name, isSpecial, act)
    }

    public var body: some View {
        Button(action: act) {
            label.foregroundStyle(Palette.ink).frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(isSpecial ? Palette.Keys.special : Palette.Keys.letter, in: .rect(cornerRadius: Metrics.Keys.letterRadius))
                .shadow(color: Palette.Keys.edge.opacity(Shadow.key.opacity), radius: Shadow.key.radius, y: Shadow.key.drop)
                .padding(.horizontal, fit.gap / 2).padding(.vertical, fit.gap / 2).contentShape(.rect)
        }
        .buttonStyle(.plain).accessibilityLabel(name).accessibilityAddTraits(.isKeyboardKey)
    }

    @ViewBuilder private var label: some View {
        switch face {
        case .letter(let letter): Text(verbatim: letter).font(fit.letterFont)
        case .word(let word): Text(verbatim: word).font(Typeface.keyWord)
        case .symbol(let symbol): Image(systemName: symbol).font(Typeface.symbol(Metrics.Dot.key.glyph)).edgeIcon(name)
        }
    }
}

/// How many keys of the top row a key is as wide as: 1.5 for shift, 5 for the space.
private struct KeyUnits: LayoutValueKey {
    static let defaultValue: Double = 1
}

extension View {
    fileprivate func keyUnits(_ units: Double) -> some View { layoutValue(key: KeyUnits.self, value: units) }
}

/// A row of keys lined up with the top row of ten. Each key gets its whole place, `units` tenths of the width; the key
/// draws itself inside it, so the room between two keys still counts as a press.
struct KeyRow: Layout {
    var inset: Double = 0

    /// Where each key starts and how wide its place is, from the left of a row `width` wide.
    static func places(units: [Double], inset: Double, width: CGFloat) -> [(x: CGFloat, width: CGFloat)] {
        let pitch = width / Metrics.Keys.row
        var x = inset * pitch
        return units.map { units in
            defer { x += units * pitch }
            return (x, units * pitch)
        }
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        CGSize(width: proposal.width ?? 0, height: proposal.height ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let places = Self.places(units: subviews.map { $0[KeyUnits.self] }, inset: inset, width: bounds.width)
        for (subview, place) in zip(subviews, places) {
            subview.place(at: CGPoint(x: bounds.minX + place.x, y: bounds.minY), proposal: ProposedViewSize(width: place.width, height: bounds.height))
        }
    }
}
