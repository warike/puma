import Foundation
import Observation
import PumaCore

/// The Puma keyboard's keys, which type without Puma: which keys show, as the field asks, and what a touch does to the
/// field (`Typing`). It reads only the text before the cursor, to know when a capital comes and what a held delete takes;
/// it keeps nothing typed and sends nothing anywhere.
@MainActor @Observable public final class TypingModel {
    public private(set) var typing = Typing()
    /// Does what a key does to the field: inserts, deletes, moves the cursor, or goes to the next keyboard.
    @ObservationIgnored public var onEdit: (Typing.Edit) -> Void = { _ in }
    /// iOS's key click, as the person set it.
    @ObservationIgnored public var onClick: () -> Void = {}
    /// The text before the cursor, as the field says it now.
    @ObservationIgnored public var before: () -> String = { "" }
    @ObservationIgnored private let time: Time

    public init(time: Time = .system) { self.time = time }

    /// The keyboard came up in a field: the keys it opens on.
    public func enter(_ field: Field) { typing.enter(field, before: before()) }

    /// The field's text or traits changed without a key: another field opens on its own keys, in the same one capitals follow.
    public func read(_ field: Field) {
        if field == typing.field { typing.textChanged(before: before()) } else { enter(field) }
    }

    /// The rows the keys stand in; `showsGlobe`: iOS draws no globe of its own under the keyboard.
    public func lines(showsGlobe: Bool) -> [KeyLine] { KeyLayout.lines(typing.plane, kind: typing.field.kind, showsGlobe: showsGlobe) }

    /// What a touch on the keys came to.
    public func take(_ effect: KeyTouch.Effect) {
        switch effect {
        case .click: onClick()
        case .press(let key): edit { $0.press(key, at: time.now(), before: $1) }
        case .type(let accent): edit { $0.type(accent, before: $1) }
        case .delete(let repeats): edit { $0.delete(repeats: repeats, before: $1) }
        case .move(let characters): onEdit(.move(characters))
        }
    }

    /// From the key to the change in the field: the time the bench reads as a key press.
    private func edit(_ press: (inout Typing, String) -> [Typing.Edit]) {
        Signposts.begin(.keyPress)
        for change in press(&typing, before()) { onEdit(change) }
        Signposts.end(.keyPress)
    }
}
