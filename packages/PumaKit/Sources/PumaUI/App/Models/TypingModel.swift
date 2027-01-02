import Foundation
import Observation
import PumaCore

/// The Puma keyboard's keys, which type without Puma: which keys show, as the field asks, the finger on them
/// (`KeyTouch`), and what a touch does to the field (`Typing`). It reads only the text before the cursor, to know when a
/// capital comes and what a held delete takes; it keeps nothing typed and sends nothing anywhere.
@MainActor @Observable public final class TypingModel {
    /// Which keys show, and the field they type in: the only parts of the typing the keys are drawn from, so that a
    /// press that changes neither leaves them as they were.
    public private(set) var plane = KeyPlane.capitals
    public private(set) var field = Field()
    /// The finger on the keys: `send(_:)` alone moves it.
    public private(set) var touch = KeyTouch.idle
    /// The typing itself, with the last key and when, which changes at every press and that nothing draws.
    @ObservationIgnored private var typing = Typing()
    /// Times the hold of the key under the finger, or the repeats of a held delete; a test awaits it.
    @ObservationIgnored private(set) var hold: Task<Void, Never>?
    /// Does what a key does to the field: inserts, deletes, moves the cursor, or goes to the next keyboard.
    @ObservationIgnored public var onEdit: (Typing.Edit) -> Void = { _ in }
    /// iOS's key click, as the person set it.
    @ObservationIgnored public var onClick: () -> Void = {}
    /// The text before the cursor, as the field says it now.
    @ObservationIgnored public var before: () -> String = { "" }
    @ObservationIgnored private let time: Time

    public init(time: Time = .system) { self.time = time }

    isolated deinit { hold?.cancel() }

    /// The keyboard came up in a field: the keys it opens on.
    public func enter(_ field: Field) { change { $0.enter(field, before: before()) } }

    /// The field's text or traits changed without a key: another field opens on its own keys, in the same one capitals follow.
    public func read(_ field: Field) {
        if field == typing.field { change { $0.textChanged(before: before()) } } else { enter(field) }
    }

    /// The rows the keys stand in; `showsGlobe`: iOS draws no globe of its own under the keyboard.
    public func lines(showsGlobe: Bool) -> [KeyLine] { KeyLayout.lines(plane, kind: field.kind, showsGlobe: showsGlobe) }

    /// The one place the finger on the keys moves: does what the move asks for, and times what the new state waits for.
    /// From the touch to the change in the field is the time the bench reads as a key press.
    public func send(_ event: KeyTouch.Event) {
        // A finger lands while another is down: the other's key counts first, and moves the plane, then the new one lands
        // on the keys as they are now, as the "i" of "Hi", held or not.
        if case .down(let key) = event, touch != .idle {
            send(.up)
            return send(.down(plane.typing(key)))
        }
        var next = touch
        let effects = next.take(event)
        let edits = effects.contains { $0 != .click }
        if edits { Signposts.begin(.keyPress) }
        let before = touch
        if next != before { touch = next }
        for effect in effects { take(effect) }
        if edits { Signposts.end(.keyPress) }
        // A finger that lands waits its own hold, even on the key the last one held: "ee" typed fast, or delete again.
        let landed = if case .down = event { true } else { false }
        if next != before || landed { schedule(touch, after: before) }
    }

    /// The keys went away, or the touch was taken from them: a held key neither types nor repeats any more.
    public func stop() { send(.cancel) }

    /// What a touch on the keys came to; VoiceOver presses keys and types accents here too.
    public func take(_ effect: KeyTouch.Effect) {
        switch effect {
        case .click: onClick()
        case .press(let key): edit { $0.press(key, at: time.now(), before: $1) }
        case .type(let accent): edit { $0.type(accent, before: $1) }
        case .delete(let repeats): edit { $0.delete(repeats: repeats, before: $1) }
        case .move(let characters): onEdit(.move(characters))
        }
    }

    /// A held key waits for its hold, a held delete repeats; any other state waits for nothing. A delete's own repeat
    /// leaves its timer running; a delete touched again starts its wait over.
    private func schedule(_ touch: KeyTouch, after before: KeyTouch) {
        if case .deleting(let repeats) = touch, repeats > 0, case .deleting = before { return }
        hold?.cancel()
        hold = switch touch {
        case .pressing: Task { [weak self, time] in
            await time.pause(Typing.hold / .seconds(1))
            guard !Task.isCancelled else { return }
            self?.send(.held)
        }
        case .deleting: Task { [weak self, time] in
            await time.pause(Typing.firstRepeat / .seconds(1))
            while !Task.isCancelled, self != nil {
                self?.send(.tick)
                await time.pause(Typing.repeatEvery / .seconds(1))
            }
        }
        case .idle, .choosing, .moving: nil
        }
    }

    private func edit(_ press: (inout Typing, String) -> [Typing.Edit]) {
        let before = before()
        for change in change({ press(&$0, before) }) { onEdit(change) }
    }

    /// Changes the typing, and the plane and the field only where they changed, so the keys redraw only then.
    @discardableResult private func change<Result>(_ act: (inout Typing) -> Result) -> Result {
        let result = act(&typing)
        if plane != typing.plane { plane = typing.plane }
        if field != typing.field { field = typing.field }
        return result
    }
}
