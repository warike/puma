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

    /// The sheet is open. Closed in any way, a field stops listening.
    public var isShown = false { didSet { if !isShown { stopListening() } } }
    /// The field that waits for a key.
    public private(set) var listening: Slot?
    public private(set) var refusal: Refusal?
    /// A key was saved a moment ago.
    public private(set) var isSaved = false
    /// What can be live, as last asked.
    public private(set) var mac: ShortcutMap.Mac

    /// Before a field listens: a dictation that runs finishes, so none is left without its keys.
    @ObservationIgnored var beforeListening: @MainActor () -> Void = {}
    @ObservationIgnored private var actions: ShortcutActions?
    @ObservationIgnored private var hiding: Task<Void, Never>?
    private let preferences: Preferences
    private let keys: any ShortcutKeys
    private let notes: NotesModel
    private let typer: any TextTyper
    private let notices: Notices

    init(preferences: Preferences, keys: any ShortcutKeys, notes: NotesModel, typer: any TextTyper, notices: Notices) {
        self.preferences = preferences
        self.keys = keys
        self.notes = notes
        self.typer = typer
        self.notices = notices
        mac = keys.mac
    }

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
        refusal = nil
        isSaved = false
        beforeListening()
        listening = slot
        keys.listen { [weak self] in self?.heard($0, for: slot) }
    }

    public func stopListening() {
        guard listening != nil else { return }
        listening = nil
        keys.stopListening()
    }

    private func heard(_ shortcut: Shortcut?, for slot: Slot) {
        listening = nil
        guard let shortcut else { return }
        mac = keys.mac
        if let problem = preferences.shortcuts.problem(adding: shortcut, to: slot.action, replacing: slot.key, on: mac) { return refuse(problem, slot) }
        let before = preferences.shortcuts
        preferences.shortcuts.put(shortcut, in: slot.action, replacing: slot.key, on: mac)
        guard rebind().contains(shortcut) else { return saved() }
        preferences.shortcuts = before
        rebind()
        refuse(.refused, slot)
    }

    public func remove(_ shortcut: Shortcut, from action: ShortcutAction) {
        stopListening()
        refusal = nil
        preferences.shortcuts.remove(shortcut, from: action, on: mac)
        rebind()
        saved()
    }

    public func reset() {
        stopListening()
        refusal = nil
        preferences.shortcuts.reset()
        rebind()
        saved()
    }

    private func refuse(_ problem: ShortcutMap.Problem, _ slot: Slot) { refusal = Refusal(slot: slot, words: problem.words) }

    private func saved() {
        isSaved = true
        hiding?.cancel()
        hiding = later(.seconds(2)) { [weak self] in self?.isSaved = false }
    }

    // MARK: The last dictation

    private var last: String? { notes.saved.filter { $0.kind == .dictation && !$0.text.isEmpty }.max { $0.date < $1.date }?.text }

    func pasteLast() {
        guard let last else { return notices.say("No dictation yet") }
        if !typer.type(last) { notices.say("Copied. Cmd+V to paste", for: 2.5) }
    }

    func copyLast() {
        guard let last else { return notices.say("No dictation yet") }
        typer.copy(last)
        notices.say("Copied")
    }
}
