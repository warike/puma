import Foundation

/// One key with the modifiers held with it, such as Opt+D, or fn alone.
public struct Shortcut: Hashable, Sendable {
    public struct Modifiers: OptionSet, Hashable, Sendable {
        public let rawValue: Int
        public init(rawValue: Int) { self.rawValue = rawValue }

        public static let control = Modifiers(rawValue: 1)
        public static let option = Modifiers(rawValue: 2)
        public static let shift = Modifiers(rawValue: 4)
        public static let command = Modifiers(rawValue: 8)

        /// The bits macOS gives these modifiers in the flags of a key event, and of a menu's key.
        private static let macBits: [(Modifiers, UInt)] = [(.control, 1 << 18), (.option, 1 << 19), (.shift, 1 << 17), (.command, 1 << 20)]

        /// From the flags of a key event of macOS; the others, as fn or Caps Lock, are left out.
        public init(macFlags: UInt) { self.init(Self.macBits.filter { macFlags & $0.1 != 0 }.map { $0.0 }) }

        /// As the flags of macOS, for a menu's key.
        public var macFlags: UInt { Self.macBits.filter { contains($0.0) }.reduce(0) { $0 | $1.1 } }

        /// In the order macOS writes them, with the names this app gives them and keeps them under.
        static let named: [(Modifiers, name: String, stored: String)] = [(.control, "Ctrl", "ctrl"), (.option, "Opt", "opt"), (.shift, "Shift", "shift"), (.command, "Cmd", "cmd")]
    }

    public enum Key: Sendable {
        /// The fn (globe) key alone.
        case fn
        /// A key by its code, and its name on the keyboard it was typed on.
        case code(Int, name: String)
    }

    public let key: Key
    public let modifiers: Modifiers

    public init(_ key: Key, _ modifiers: Modifiers = []) {
        self.key = key
        self.modifiers = modifiers
    }

    public static let fn = Shortcut(.fn)
    public static func code(_ code: Int, _ name: String, _ modifiers: Modifiers = []) -> Shortcut { Shortcut(.code(code, name: name), modifiers) }

    // The codes of the keys the rules name, as macOS numbers them on any keyboard.
    public static let d = 2, m = 46, escape = 53

    public var code: Int? { if case .code(let code, _) = key { code } else { nil } }

    /// Each key to draw on its own cap: the modifiers first, then the key.
    public var parts: [String] {
        switch key {
        case .fn: ["fn"]
        case .code(_, let name): Modifiers.named.filter { modifiers.contains($0.0) }.map { $0.name } + [name]
        }
    }

    /// How the texts of the app say it, such as "Opt+D".
    public var text: String { parts.joined(separator: "+") }

    /// Two shortcuts are one when the same keys are pressed; the name is only how it was written.
    public static func == (one: Shortcut, other: Shortcut) -> Bool { one.code == other.code && one.modifiers == other.modifiers }
    public func hash(into hasher: inout Hasher) {
        hasher.combine(code)
        hasher.combine(modifiers.rawValue)
    }

    // MARK: Kept as text

    /// "fn", or the modifiers, the code and the name: "opt,shift|46|M".
    public var stored: String {
        switch key {
        case .fn: "fn"
        case .code(let code, let name): "\(Modifiers.named.filter { modifiers.contains($0.0) }.map { $0.stored }.joined(separator: ","))|\(code)|\(name)"
        }
    }

    public init?(stored: String) {
        if stored == "fn" {
            self = .fn
            return
        }
        let parts = stored.split(separator: "|", maxSplits: 2, omittingEmptySubsequences: false)
        guard parts.count == 3, let code = Int(parts[1]), Self.codes.contains(code), !parts[2].isEmpty else { return nil }
        let names = parts[0].split(separator: ",").map(String.init)
        let known = Modifiers.named.filter { names.contains($0.stored) }
        guard known.count == names.count else { return nil }
        self = .code(code, String(parts[2]), Modifiers(known.map { $0.0 }))
    }

    // MARK: What a key is

    /// The codes a key of a Mac keyboard can have.
    public static let codes = 0...127

    /// The keys that are only modifiers: Cmd, Shift, Caps Lock, Opt, Ctrl and fn, on either side.
    static let modifierCodes: Set = [54, 55, 56, 57, 58, 59, 60, 61, 62, 63]
    /// F1 to F20, which are fine without a modifier.
    static let functionCodes: [Int: String] = [122: "F1", 120: "F2", 99: "F3", 118: "F4", 96: "F5", 97: "F6", 98: "F7", 100: "F8", 101: "F9", 109: "F10", 103: "F11",
                                               111: "F12", 105: "F13", 107: "F14", 113: "F15", 106: "F16", 64: "F17", 79: "F18", 80: "F19", 90: "F20"]
    private static let otherNames: [Int: String] = [49: "Space", 36: "Return", 76: "Enter", 48: "Tab", 51: "Delete", 117: "Del", 53: "Esc", 123: "←", 124: "→", 125: "↓",
                                                    126: "↑", 115: "Home", 119: "End", 116: "Page Up", 121: "Page Down"]

    /// 1 for F1, up to 20 for F20; nil for any other key.
    public var functionKey: Int? { code.flatMap { Self.functionCodes[$0] }.flatMap { Int($0.dropFirst()) } }

    /// The name of a key that prints nothing, such as Space or F5; nil for a key that prints a letter or a sign.
    public static func name(ofCode code: Int) -> String? { functionCodes[code] ?? otherNames[code] }

    /// With Cmd, the keys of Puma's own menus and of macOS: taken everywhere, they would no longer work.
    private static let reserved: [(name: String, modifiers: Modifiers)] = ["Q", "W", "H", "M", "Z", "X", "C", "V", "A", ",", "0", "Tab", "Space", "`"].map { ($0, Modifiers.command) }
        + [("Z", [.command, .shift]), ("Esc", [.command, .option]), ("Space", [.control]), ("Space", [.command, .option])]

    public static func isReserved(name: String, modifiers: Modifiers) -> Bool {
        reserved.contains { $0.name.caseInsensitiveCompare(name) == .orderedSame && $0.modifiers == modifiers }
    }

    var isReserved: Bool {
        guard case .code(_, let name) = key else { return false }
        return Self.isReserved(name: name, modifiers: modifiers)
    }
}
