import PumaCore
import SwiftUI

/// The keys of the Puma keyboard in the rows of the system's keyboard, as the field asks (`KeyLayout`). A finger presses
/// the key nearest to it, so the room between keys and beside the edge keys counts too; a letter shows over the key
/// while it is held on an iPhone, a held letter offers its accents, a held delete repeats, and the held space moves the
/// cursor. It takes its size from the `LetterKeyboard` it stands in, and hands each touch's outcome to `act`.
public struct LetterKeys: View {
    private struct Spot: Identifiable {
        let id: Int
        let key: Key
        let frame: CGRect
    }

    private let lines: [KeyLine]
    private let plane: KeyPlane
    private let returnWord: String?
    private let act: (KeyTouch.Effect) -> Void
    @State private var touch = KeyTouch.idle
    /// Times the hold of the key under the finger, or the repeats of a held delete.
    @State private var hold: Task<Void, Never>?
    @State private var width: CGFloat = 0
    @Environment(\.keyboardFit) private var fit

    /// `lines`: the rows, from `KeyLayout.lines`; `returnWord`: the field's word on the return key, nil for the glyph.
    public init(lines: [KeyLine], plane: KeyPlane, returnWord: String?, act: @escaping (KeyTouch.Effect) -> Void) {
        self.lines = lines
        self.plane = plane
        self.returnWord = returnWord
        self.act = act
    }

    private var spots: [Spot] {
        let rowHeight = Double(fit.key + fit.gap), perRow = lines.map(\.keys.count).max() ?? 0
        return KeyLayout.frames(lines, width: Double(width), rowHeight: rowHeight).enumerated().map { index, spot in
            Spot(id: index * (perRow + 1), key: spot.key, frame: spot.frame)
        }
    }

    public var body: some View {
        let spots = spots
        ZStack(alignment: .topLeading) {
            ForEach(spots) { spot in
                Button { act(.press(spot.key)) } label: { KeyCap(spot.key, plane: plane, returnWord: returnWord) }
                    .buttonStyle(.plain).accessibilityLabel(KeyCap.name(of: spot.key, plane: plane))
                    .accessibilityAddTraits(spot.key == .shift && plane != .small && plane.isLetters ? [.isKeyboardKey, .isSelected] : .isKeyboardKey)
                    .frame(width: spot.frame.width, height: spot.frame.height).offset(x: spot.frame.minX, y: spot.frame.minY)
            }
            if let spot = spots.first(where: { $0.key == touch.shown }), case .text(let text) = spot.key, fit != .pad {
                KeyBalloon(text, over: spot.frame)
            }
            if case .choosing(let key, let accents, let chosen) = touch, let spot = spots.first(where: { $0.key == key }) {
                AccentBalloon(accents, chosen: chosen, over: accentFrame(spot.frame, count: accents.count))
            }
        }
        .frame(maxWidth: .infinity, alignment: .topLeading).frame(height: CGFloat(lines.count) * (fit.key + fit.gap), alignment: .top)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .contentShape(.rect)
        .highPriorityGesture(DragGesture(minimumDistance: 0).onChanged { moved($0, in: spots) }.onEnded { _ in send(.up) })
    }

    private func nearest(_ point: CGPoint, in spots: [Spot]) -> Key? { KeyLayout.nearest(to: point, in: spots.map { ($0.key, $0.frame) }) }

    /// The accents stand over the held key from its left, and end at the keyboard's right edge where they would pass it.
    private func accentFrame(_ key: CGRect, count: Int) -> CGRect {
        let wide = key.width * CGFloat(count)
        return CGRect(x: min(key.minX, width - wide), y: key.minY, width: wide, height: key.height)
    }

    private func moved(_ drag: DragGesture.Value, in spots: [Spot]) {
        switch touch {
        case .idle:
            guard let key = nearest(drag.startLocation, in: spots) else { return }
            send(.down(key))
        case .pressing(let key):
            guard let under = nearest(drag.location, in: spots), under != key else { return }
            send(.over(under))
        case .choosing(let key, let accents, _):
            guard let spot = spots.first(where: { $0.key == key }) else { return }
            let frame = accentFrame(spot.frame, count: accents.count)
            send(.chose(Int((drag.location.x - frame.minX) / max(spot.frame.width, 1))))
        case .moving: send(.slide(Double(drag.translation.width)))
        case .deleting: break
        }
    }

    /// Moves the touch, does what comes back, and times what the new state waits for.
    private func send(_ event: KeyTouch.Event) {
        let before = touch
        for effect in touch.take(event) { act(effect) }
        guard touch != before else { return }
        switch touch {
        case .deleting(0):
            hold?.cancel()
            hold = later(Typing.firstRepeat) { hold = every(Typing.repeatEvery) { send(.tick) } }
        case .pressing:
            hold?.cancel()
            hold = later(Typing.hold) { send(.held) }
        case .idle, .choosing, .moving:
            hold?.cancel()
            hold = nil
        case .deleting: break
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
    @Environment(\.keyboardFit) private var fit

    init(_ key: Key, plane: KeyPlane, returnWord: String?) {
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
        name = Self.name(of: key, plane: plane)
    }

    /// What VoiceOver says for the key.
    static func name(of key: Key, plane: KeyPlane) -> String {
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
            .background(isLetter ? Palette.Keys.letter : Palette.Keys.special, in: .rect(cornerRadius: Metrics.Keys.letterRadius))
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
