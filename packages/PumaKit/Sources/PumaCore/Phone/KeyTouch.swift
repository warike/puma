/// A finger on the Puma keyboard, from touching down to lifting, one state at a time: a key pressed, a held letter
/// showing its accents, a held delete repeating, or the held space moving the cursor. `take(_:)` alone moves it; the
/// keys do what comes back, and time the holds and the repeats. It follows the newest finger: one that lands while
/// another is down ends that one's touch as a lift would, so two thumbs typing fast lose no key.
public enum KeyTouch: Equatable, Sendable {
    case idle
    /// On a key: it counts when the finger lifts, and a letter shows over it meanwhile.
    case pressing(Key)
    /// A held letter shows its accents; `chosen` is the one under the finger.
    case choosing(Key, accents: [String], chosen: Int)
    /// A held delete, repeated this many times so far.
    case deleting(repeats: Int)
    /// The held space moves the cursor: it has moved it `moved` characters so far.
    case moving(moved: Int)

    public enum Event: Equatable, Sendable {
        /// A finger touches down on the key nearest to it, the first, or a second one while another is still down.
        case down(Key)
        /// The finger slid; this key is nearest now.
        case over(Key)
        /// The finger stayed `Typing.hold`.
        case held
        /// A held delete's next repeat.
        case tick
        /// The finger went this far sideways since it touched down.
        case slide(Double)
        /// The accent under the finger.
        case chose(Int)
        case up, cancel
    }

    public enum Effect: Equatable, Sendable {
        /// iOS's key click, as the person set it.
        case click
        /// The key counts.
        case press(Key)
        /// An accent is typed.
        case type(String)
        /// A held delete takes its `repeats`th bite.
        case delete(repeats: Int)
        /// The cursor moves by this many characters.
        case move(Int)
    }

    /// The one place the touch moves. A move it refuses leaves it as it was and does nothing.
    public mutating func take(_ event: Event) -> [Effect] {
        switch (self, event) {
        case (.idle, .down(.delete)):
            self = .deleting(repeats: 0)
            return [.click, .delete(repeats: 0)]
        case (.idle, .down(let key)):
            self = .pressing(key)
            return [.click]
        // A letter slides to the letter under the finger, as on the system's keyboard; other keys stay pressed.
        case (.pressing(.text), .over(.text(let text))):
            self = .pressing(.text(text))
            return []
        case (.pressing(.text(let text)), .held) where !Typing.accents(of: text).isEmpty:
            self = .choosing(.text(text), accents: Typing.accents(of: text), chosen: 0)
            return []
        case (.pressing(.space), .held):
            self = .moving(moved: 0)
            return []
        case (.choosing(let key, let accents, _), .chose(let index)):
            self = .choosing(key, accents: accents, chosen: min(max(index, 0), accents.count - 1))
            return []
        case (.deleting(let repeats), .tick):
            self = .deleting(repeats: repeats + 1)
            return [.delete(repeats: repeats + 1)]
        case (.moving(let moved), .slide(let distance)):
            let target = Int(distance / Typing.pointsPerCharacter)
            self = .moving(moved: target)
            return target == moved ? [] : [.move(target - moved)]
        case (.pressing(let key), .up):
            self = .idle
            return [.press(key)]
        case (.choosing(_, let accents, let chosen), .up):
            self = .idle
            return [.type(accents[chosen])]
        case (.deleting, .up), (.moving, .up), (.pressing, .cancel), (.choosing, .cancel), (.deleting, .cancel), (.moving, .cancel):
            self = .idle
            return []
        // A second finger lands while the first is down: the first counts as lifted, and the touch follows the second.
        case (.pressing, .down), (.choosing, .down), (.deleting, .down), (.moving, .down):
            return take(.up) + take(event)
        // Refused: a hold of a key without one, a slide or a tick out of place, a lift or a cancel with no finger.
        default: return []
        }
    }

    /// The key the finger is on, whose letter shows over it.
    public var shown: Key? { if case .pressing(let key) = self { key } else { nil } }

    /// The key that looks pressed, as on the system's keyboard: the one under the finger, a held delete, the held space.
    public var pressed: Key? {
        switch self {
        case .pressing(let key): key
        case .deleting: .delete
        case .moving: .space
        case .idle, .choosing: nil
        }
    }
}
