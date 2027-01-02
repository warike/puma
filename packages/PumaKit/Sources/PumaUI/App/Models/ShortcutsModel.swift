import Foundation
import Observation
import PumaCore

/// The keys of each action: which are live, what they are called, and the sheet where the person changes them.
@MainActor @Observable public final class ShortcutsModel {
    /// A field of the sheet: an action, and the key it shows; nil: the one to add.
    public struct Slot: Hashable, Identifiable, Sendable {
        public let action: ShortcutAction
        public let key: Shortcut?

        public var id: String { "\(action.rawValue) \(key?.stored ?? "new")" }

        public init(_ action: ShortcutAction, _ key: Shortcut?) {
            self.action = action
            self.key = key
        }
    }

    /// Why a key was not taken, said under the field it was for.
    public struct Refusal: Equatable, Sendable {
        public let slot: Slot
        public let words: String
    }

    /// What the fields say: nothing, one waits for a key, or a key was refused and why. It goes on whether the sheet
    /// shows or not: a refusal is still there when the sheet opens again.
    public enum Field: Equatable, Sendable {
        case idle, listening(Slot), refused(Refusal)

        enum Move: Equatable, Sendable { case listen(Slot), stop, refuse(Refusal), clear }

        /// Where `move` takes the fields; nil: it is refused and nothing changes. Only a field that listens stops or is
        /// refused, and only a refusal is cleared.
        func after(_ move: Move) -> Self? {
            switch (self, move) {
            case (_, .listen(let slot)): .listening(slot)
            case (.listening, .stop): .idle
            case (.listening, .refuse(let refusal)): .refused(refusal)
            case (.refused, .clear): .idle
            default: nil
            }
        }
    }

    /// The sheet is open. Closed in any way, a field stops listening.
    public var isShown = false { didSet { if !isShown { stopListening() } } }
    public private(set) var field = Field.idle
    /// What can be live, as last asked.
    public private(set) var mac: ShortcutMap.Mac

    /// Before a field listens: a dictation that runs finishes, so none is left without its keys.
    @ObservationIgnored var beforeListening: @MainActor () -> Void = {}
    @ObservationIgnored private var actions: ShortcutActions?
    private let preferences: Preferences
    private let keys: any ShortcutKeys
    private let toasts: Toasts

    init(preferences: Preferences, keys: any ShortcutKeys, toasts: Toasts) {
        self.preferences = preferences
        self.keys = keys
        self.toasts = toasts
        mac = keys.mac
    }

    /// The field that waits for a key.
    public var listening: Slot? { if case .listening(let slot) = field { slot } else { nil } }
    public var refusal: Refusal? { if case .refused(let refusal) = field { refusal } else { nil } }

    public var names: ShortcutNames { preferences.shortcuts.names(on: mac) }
    /// The keys bound now.
    public var live: [ShortcutAction: [Shortcut]] { preferences.shortcuts.live(on: mac) }
    public func keys(for action: ShortcutAction) -> [Shortcut] { preferences.shortcuts.keys(for: action, on: mac) }
    public func canAdd(to action: ShortcutAction) -> Bool { preferences.shortcuts.canAdd(to: action, on: mac) }
    public func canRemove(_ shortcut: Shortcut, from action: ShortcutAction) -> Bool { preferences.shortcuts.canRemove(shortcut, from: action, on: mac) }

    // MARK: Binding

    func bind(_ actions: ShortcutActions) {
        self.actions = actions
        rebind()
    }

    /// Binds what is live now; gives back what macOS refused.
    @discardableResult func rebind() -> Set<Shortcut> {
        mac = keys.mac
        guard let actions else { return [] }
        return keys.bind(live, to: actions)
    }

    // MARK: Changing a key

    public func listen(for slot: Slot) {
        beforeListening()
        move(.listen(slot))
        keys.listen { [weak self] in self?.heard($0, for: slot) }
    }

    public func stopListening() {
        guard listening != nil else { return }
        move(.stop)
        keys.stopListening()
    }

    private func heard(_ shortcut: Shortcut?, for slot: Slot) {
        guard let shortcut else { return move(.stop) }
        mac = keys.mac
        if let problem = preferences.shortcuts.problem(adding: shortcut, to: slot.action, replacing: slot.key, on: mac) { return refuse(problem, slot) }
        let before = preferences.shortcuts
        preferences.shortcuts.put(shortcut, in: slot.action, replacing: slot.key, on: mac)
        guard rebind().contains(shortcut) else {
            move(.stop)
            return saved()
        }
        preferences.shortcuts = before
        rebind()
        refuse(.refused, slot)
    }

    public func remove(_ shortcut: Shortcut, from action: ShortcutAction) {
        stopListening()
        move(.clear)
        preferences.shortcuts.remove(shortcut, from: action, on: mac)
        rebind()
        saved()
    }

    public func reset() {
        stopListening()
        move(.clear)
        let before = preferences.shortcuts
        preferences.shortcuts.reset()
        rebind()
        if preferences.shortcuts != before { saved() }
    }

    private func refuse(_ problem: ShortcutMap.Problem, _ slot: Slot) { move(.refuse(Refusal(slot: slot, words: problem.words))) }

    private func saved() { toasts.show(.shortcutSaved) }

    /// The one place the fields move.
    private func move(_ move: Field.Move) { if let next = field.after(move) { field = next } }
}
