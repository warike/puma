import PumaCore
import SwiftUI

/// The keys of the Puma keyboard in the rows of the system's keyboard, as the field asks (`KeyLayout`). A finger presses
/// the key nearest to it, so the room between keys and beside the edge keys counts too; a letter shows over the key
/// while it is held on an iPhone, a held letter offers its accents, a held delete repeats, and the held space moves the
/// cursor. Each finger that lands counts, so two thumbs typing fast lose no key. It takes its size from the
/// `LetterKeyboard` it stands in; the finger on it (`KeyTouch`) is its model's, which `send` moves and which does
/// what comes back. VoiceOver presses a key, or types one of its accents, through `act`.
public struct LetterKeys: View {
    private let lines: [KeyLine]
    private let plane: KeyPlane
    private let returnWord: String?
    private let touch: KeyTouch
    private let send: (KeyTouch.Event) -> Void
    private let act: (KeyTouch.Effect) -> Void
    /// Each key's place, worked out again only when the rows, the width or the size of the keyboard change.
    @State private var spots: [KeySpot] = []
    @State private var width: CGFloat = 0
    @Environment(\.keyboardFit) private var fit

    /// `lines`: the rows, from `KeyLayout.lines`; `returnWord`: the field's word on the return key, nil for the glyph.
    public init(lines: [KeyLine], plane: KeyPlane, returnWord: String?, touch: KeyTouch, send: @escaping (KeyTouch.Event) -> Void,
                act: @escaping (KeyTouch.Effect) -> Void) {
        self.lines = lines
        self.plane = plane
        self.returnWord = returnWord
        self.touch = touch
        self.send = send
        self.act = act
    }

    /// What the places depend on.
    private struct Room: Equatable {
        let lines: [KeyLine]
        let width: CGFloat
        let fit: KeyboardFit
    }

    public var body: some View {
        ZStack(alignment: .topLeading) {
            KeyGrid(spots: spots, plane: plane, returnWord: returnWord, act: act).equatable()
            if let spot = spots.first(where: { $0.key == touch.pressed }) {
                // A letter on an iPhone shows larger over the key; any other key darkens, or lightens, where it is.
                if case .text(let text) = spot.key, fit != .pad {
                    KeyBalloon(text, over: spot.rect)
                } else {
                    KeyCap(spot.key, plane: plane, returnWord: returnWord, isPressed: true)
                        .placed(at: spot.rect)
                        .allowsHitTesting(false).accessibilityHidden(true)
                }
            }
            if case .choosing(let key, let accents, let chosen) = touch, let spot = spots.first(where: { $0.key == key }) {
                AccentBalloon(accents, chosen: chosen, over: Self.accentFrame(spot.rect, count: accents.count, width: width))
            }
        }
        .frame(maxWidth: .infinity, alignment: .topLeading).frame(height: CGFloat(lines.count) * (fit.key + fit.gap), alignment: .top)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .onChange(of: Room(lines: lines, width: width, fit: fit), initial: true) { _, room in
            spots = KeyLayout.spots(room.lines, width: Double(room.width), rowHeight: Double(room.fit.key + room.fit.gap))
        }
        .overlay { TouchSurface { finger in Self.event(for: finger, touch: touch, spots: spots, width: width).map(send) } }
        // The letters give way to the listening pane, or the keyboard hides, with a finger on them: nothing held counts.
        .onDisappear { send(.cancel) }
    }

    /// What a finger on the surface is to the touch: the key nearest to where it landed or went, the accent under it,
    /// how far the held space went, its lift, or its loss. Nil: nothing for the touch.
    static func event(for finger: TouchSurface.Event, touch: KeyTouch, spots: [KeySpot], width: CGFloat) -> KeyTouch.Event? {
        switch (finger, touch) {
        case (.down(let point), _): return KeyLayout.nearest(x: Double(point.x), y: Double(point.y), in: spots).map(KeyTouch.Event.down)
        case (.moved(let point, _), .pressing(let key)):
            guard let under = KeyLayout.nearest(x: Double(point.x), y: Double(point.y), in: spots), under != key else { return nil }
            return .over(under)
        case (.moved(let point, _), .choosing(let key, let accents, _)):
            guard let spot = spots.first(where: { $0.key == key }) else { return nil }
            let frame = accentFrame(spot.rect, count: accents.count, width: width)
            return .chose(Int((point.x - frame.minX) / max(spot.rect.width, 1)))
        case (.moved(let point, let start), .moving): return .slide(Double(point.x - start.x))
        case (.moved, .idle), (.moved, .deleting): return nil
        case (.up, _): return .up
        case (.cancelled, _): return .cancel
        }
    }

    /// The accents stand over the held key from its left, and end at the keyboard's right edge where they would pass it.
    static func accentFrame(_ key: CGRect, count: Int, width: CGFloat) -> CGRect {
        let wide = key.width * CGFloat(count)
        return CGRect(x: min(key.minX, width - wide), y: key.minY, width: wide, height: key.height)
    }
}

private extension View {
    /// Laid out where the key stands, not drawn there by an offset: VoiceOver and the tests find a key where it is seen.
    func placed(at rect: CGRect) -> some View {
        frame(width: rect.width, height: rect.height).padding(.leading, rect.minX).padding(.top, rect.minY)
    }
}

private extension KeySpot {
    /// Its place, as SwiftUI draws it.
    var rect: CGRect { CGRect(x: frame.x, y: frame.y, width: frame.width, height: frame.height) }
}

/// The keys themselves, drawn again only when their places, their plane or the return key's word change: a press that
/// changes none of them, or a finger moving, leaves them as they were. Each is a button for VoiceOver, with its accents
/// as actions; a finger reaches them through the surface over them.
struct KeyGrid: View, Equatable {
    let spots: [KeySpot]
    let plane: KeyPlane
    let returnWord: String?
    let act: (KeyTouch.Effect) -> Void

    nonisolated static func == (one: KeyGrid, other: KeyGrid) -> Bool {
        one.spots == other.spots && one.plane == other.plane && one.returnWord == other.returnWord
    }

    var body: some View {
        // Its own stack: the keys of a body that is more than one view would be stacked one under the other.
        ZStack(alignment: .topLeading) {
            ForEach(spots) { spot in
                // A key for VoiceOver, not a `Button`: a finger reaches it through the surface, and a button each, with
                // its style and its gestures, costs the keyboard 2 MB that iOS counts against it (docs/performance.md).
                KeyCap(spot.key, plane: plane, returnWord: returnWord)
                    .accessibilityElement(children: .ignore).accessibilityLabel(KeyCap.named(spot.key, plane: plane))
                    .accessibilityAddTraits(spot.key == .shift && plane != .small && plane.isLetters ? [.isButton, .isKeyboardKey, .isSelected] : [.isButton, .isKeyboardKey])
                    .accessibilityAction { act(.press(spot.key)) }
                    .accessibilityActions {
                        ForEach(KeyAccent.all(KeyCap.accents(of: spot.key))) { accent in Button(accent.text) { act(.type(accent.text)) } }
                    }
                    .placed(at: spot.rect)
            }
        }
    }
}

/// One key as the system's keyboard draws it: a letter, a word or a glyph on the key's fill, with the hard edge under
/// it. It fills its place in the row less the room around it.
struct KeyCap: View {
    private enum Face { case letter(String), word(String), symbol(String) }
    private let face: Face
    private let name: String
    private let isLetter: Bool
    private let isPressed: Bool
    @Environment(\.keyboardFit) private var fit

    /// `isPressed`: the finger is on it, and it takes the other key's fill, as the system's keys do.
    init(_ key: Key, plane: KeyPlane, returnWord: String?, isPressed: Bool = false) {
        self.isPressed = isPressed
        switch key {
        case .text(let text): face = text.count == 1 ? .letter(text) : .word(text)
        case .space: face = .word("Puma")
        case .delete: face = .symbol("delete.left")
        case .globe: face = .symbol("globe")
        case .newLine: face = returnWord.map(Face.word) ?? .symbol("return")
        case .flip: face = .word(plane.isLetters ? "123" : "ABC")
        case .shift:
            face = switch plane {
            case .small: .symbol("shift")
            case .capitals: .symbol("shift.fill")
            case .locked: .symbol("capslock.fill")
            case .figures: .word("#+=")
            case .symbols: .word("123")
            }
        }
        isLetter = if case .text = key { true } else { key == .space }
        name = Self.named(key, plane: plane)
    }

    /// A letter key is light and greys while pressed; a key that types no letter is grey and lights up while pressed.
    static func fill(isLetter: Bool, isPressed: Bool) -> Color { isLetter != isPressed ? Palette.Keys.letter : Palette.Keys.special }

    /// The accents VoiceOver offers on a letter key, as a held finger does.
    static func accents(of key: Key) -> [String] { if case .text(let text) = key { Typing.accents(of: text) } else { [] } }

    /// What VoiceOver says for the key.
    static func named(_ key: Key, plane: KeyPlane) -> String {
        switch key {
        case .text(let text): text
        case .space: "Space"
        case .delete: "Delete"
        case .globe: "Next keyboard"
        case .newLine: "Return"
        case .flip: plane.isLetters ? "Numbers" : "Letters"
        case .shift: plane == .figures ? "Symbols" : plane == .symbols ? "Numbers" : "Shift"
        }
    }

    var body: some View {
        label.foregroundStyle(Palette.ink).frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Self.fill(isLetter: isLetter, isPressed: isPressed), in: .rect(cornerRadius: Metrics.Keys.letterRadius))
            .castShadow(.key, color: Palette.Keys.edge)
            .padding(.horizontal, fit.gap / 2).padding(.vertical, fit.gap / 2)
    }

    @ViewBuilder private var label: some View {
        switch face {
        case .letter(let letter): Text(verbatim: letter).font(fit.letterFont)
        case .word(let word): Text(verbatim: word).font(Typeface.keyWord).lineLimit(1).minimumScaleFactor(Metrics.Keys.leastWord)
        case .symbol(let symbol): Image(systemName: symbol).font(Typeface.keyGlyph).edgeIcon(name)
        }
    }
}
