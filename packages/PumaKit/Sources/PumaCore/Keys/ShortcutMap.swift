import Foundation

/// What a shortcut does.
public enum ShortcutAction: String, CaseIterable, Identifiable, Sendable {
    /// Hold to speak, let go to paste. A tap starts hands-free, and the next press finishes.
    case pushToTalk
    /// Press to start, and again to finish.
    case handsFree
    case notetaker
    /// Only while dictating: stops and keeps nothing.
    case cancel
    case pasteLast
    case copyLast

    public var id: String { rawValue }

    public var name: String {
        switch self {
        case .pushToTalk: "Push to talk"
        case .handsFree: "Hands-free"
        case .notetaker: "Start Notetaker"
        case .cancel: "Cancel"
        case .pasteLast: "Paste last transcript"
        case .copyLast: "Copy last transcript"
        }
    }

    public var about: String {
        switch self {
        case .pushToTalk: "Hold to say something short"
        case .handsFree: "Press to start, and again to stop"
        case .notetaker: "Starts and stops taking notes"
        case .cancel: "While dictating: stops and keeps nothing"
        case .pasteLast: "Pastes your last dictation where you type"
        case .copyLast: "Puts your last dictation on the clipboard"
        }
    }

    /// The texts of the app name its key, so it keeps one.
    var needsKey: Bool { self == .pushToTalk || self == .notetaker }
}

/// The keys of each action: what the person chose, over the defaults.
public struct ShortcutMap: Equatable, Sendable {
    /// What can be live on this Mac now.
    public struct Mac: Equatable, Sendable {
        /// Accessibility is allowed, so fn can be read.
        public let hasFn: Bool
        /// Another dictation app runs and has fn and Opt+M.
        public let sharesKeys: Bool

        public init(hasFn: Bool, sharesKeys: Bool) {
            self.hasFn = hasFn
            self.sharesKeys = sharesKeys
        }

        func canUse(_ shortcut: Shortcut) -> Bool { shortcut != .fn || (hasFn && !sharesKeys) }
    }

    public enum Problem: Equatable, Sendable {
        case modifierAlone, needsModifier, reserved, usedBy(ShortcutAction), alreadyThere, fnNeedsAccess
        /// macOS did not let Puma have it.
        case refused

        public var words: String {
            switch self {
            case .modifierAlone: "Add a letter, a number or a sign to it"
            case .needsModifier: "Hold Ctrl, Opt or Cmd with it"
            case .reserved: "macOS or Puma uses this key"
            case .usedBy(let action): "\(action.name) has it"
            case .alreadyThere: "It is there already"
            case .fnNeedsAccess: "fn needs Accessibility for Puma in System Settings"
            case .refused: "macOS did not give Puma this key"
            }
        }
    }

    /// At most this many keys for one action.
    public static let most = 2

    /// The actions the person changed. An action that is not here has its defaults.
    private var chosen: [ShortcutAction: [Shortcut]]

    public init() { chosen = [:] }

    public static func defaults(_ action: ShortcutAction, sharesKeys: Bool) -> [Shortcut] {
        switch action {
        case .pushToTalk: [.fn, .code(Shortcut.d, "D", [.option])]
        case .notetaker: [.code(Shortcut.m, "M", sharesKeys ? [.option, .shift] : [.option])]
        case .cancel: [.code(Shortcut.escape, "Esc")]
        case .handsFree, .pasteLast, .copyLast: []
        }
    }

    /// The keys shown for an action: the person's, or the defaults.
    public func keys(for action: ShortcutAction, on mac: Mac) -> [Shortcut] { chosen[action] ?? Self.defaults(action, sharesKeys: mac.sharesKeys) }

    /// The keys to bind now. fn is left out without Accessibility and while another dictation app runs. An action whose
    /// keys all left takes its defaults that can be live, where no other action has them.
    public func live(on mac: Mac) -> [ShortcutAction: [Shortcut]] {
        let shown = Dictionary(uniqueKeysWithValues: ShortcutAction.allCases.map { ($0, keys(for: $0, on: mac)) })
        return shown.reduce(into: [ShortcutAction: [Shortcut]]()) { live, pair in
            let usable = pair.value.filter(mac.canUse)
            guard usable.isEmpty, chosen[pair.key] != nil else {
                live[pair.key] = usable
                return
            }
            let others = Set(shown.filter { $0.key != pair.key }.flatMap(\.value))
            live[pair.key] = Self.defaults(pair.key, sharesKeys: mac.sharesKeys).filter { mac.canUse($0) && !others.contains($0) }
        }
    }

    /// What the texts call the keys now: the first live one, or the first shown.
    public func names(on mac: Mac) -> ShortcutNames {
        let live = live(on: mac)
        let name = { (action: ShortcutAction) in (live[action]?.first ?? keys(for: action, on: mac).first)?.text ?? "" }
        return ShortcutNames(dictate: name(.pushToTalk), notetaker: name(.notetaker), isShared: mac.sharesKeys)
    }

    // MARK: Changes

    /// Why `shortcut` cannot go to `action` in place of `old`; nil: it can.
    public func problem(adding shortcut: Shortcut, to action: ShortcutAction, replacing old: Shortcut?, on mac: Mac) -> Problem? {
        if let code = shortcut.code {
            if Shortcut.modifierCodes.contains(code) { return .modifierAlone }
            let isEscapeToCancel = action == .cancel && code == Shortcut.escape && shortcut.modifiers.isEmpty
            if Shortcut.functionCodes[code] == nil, !isEscapeToCancel, shortcut.modifiers.isDisjoint(with: [.control, .option, .command]) { return .needsModifier }
            if shortcut.isReserved { return .reserved }
        } else if !mac.hasFn { return .fnNeedsAccess }
        if shortcut != old, keys(for: action, on: mac).contains(shortcut) { return .alreadyThere }
        if let other = ShortcutAction.allCases.first(where: { $0 != action && anyKeys(of: $0).contains(shortcut) }) { return .usedBy(other) }
        return nil
    }

    /// The keys an action has, whether another dictation app runs or not: a key taken while one runs must not clash
    /// when it stops.
    /// An action of the texts left with fn alone falls back to its defaults when fn cannot be read, so they stay its own.
    private func anyKeys(of action: ShortcutAction) -> [Shortcut] {
        let defaults = Self.defaults(action, sharesKeys: false) + Self.defaults(action, sharesKeys: true)
        guard let chosen = chosen[action] else { return defaults }
        return action.needsKey && chosen.allSatisfy { $0 == .fn } ? chosen + defaults : chosen
    }

    /// Puts `shortcut` in place of `old`, or after the others. Ask `problem` first.
    public mutating func put(_ shortcut: Shortcut, in action: ShortcutAction, replacing old: Shortcut?, on mac: Mac) {
        var keys = keys(for: action, on: mac)
        if let old, let place = keys.firstIndex(of: old) { keys[place] = shortcut } else { keys.append(shortcut) }
        chosen[action] = Array(keys.prefix(Self.most))
    }

    public mutating func remove(_ shortcut: Shortcut, from action: ShortcutAction, on mac: Mac) {
        guard canRemove(shortcut, from: action, on: mac) else { return }
        chosen[action] = keys(for: action, on: mac).filter { $0 != shortcut }
    }

    /// An action of the texts keeps one key, and never only fn while its defaults, which stand in for fn, are another's.
    public func canRemove(_ shortcut: Shortcut, from action: ShortcutAction, on mac: Mac) -> Bool {
        guard action.needsKey else { return true }
        let left = keys(for: action, on: mac).filter { $0 != shortcut }
        guard left.allSatisfy({ $0 == .fn }) else { return true }
        let others = ShortcutAction.allCases.filter { $0 != action }.flatMap { anyKeys(of: $0) }
        return !left.isEmpty && Self.defaults(action, sharesKeys: mac.sharesKeys).allSatisfy { $0 == .fn || !others.contains($0) }
    }
    public func canAdd(to action: ShortcutAction, on mac: Mac) -> Bool { keys(for: action, on: mac).count < Self.most }

    public mutating func reset() { chosen = [:] }

    // MARK: Kept as text

    /// For each changed action, its keys as text.
    public var stored: [String: [String]] { Dictionary(uniqueKeysWithValues: chosen.map { ($0.key.rawValue, $0.value.map(\.stored)) }) }

    /// What was kept. An action that cannot be read, or none of whose keys can, has its defaults.
    public init(stored: [String: Any]?) {
        chosen = (stored ?? [:]).reduce(into: [:]) { chosen, pair in
            guard let action = ShortcutAction(rawValue: pair.key), let texts = pair.value as? [String] else { return }
            let keys = texts.compactMap(Shortcut.init(stored:))
            if keys.count == texts.count || !keys.isEmpty { chosen[action] = Array(keys.prefix(Self.most)) }
        }
    }
}
