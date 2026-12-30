import Foundation

/// How the speakers of a note are shown: "Speaker 1" may be Anna, and one of them is you.
public struct Voices: Sendable, Equatable {
    public var names: [String: String]
    /// Your own name; empty: just "You".
    public var me: String

    public init(names: [String: String]? = nil, me: String = "") {
        self.names = names ?? [:]
        self.me = me
    }

    private static let you = Side.room.rawValue
    private static let numbered = "Speaker "

    /// Without "(You)" behind it.
    public func plain(_ who: String) -> String { names[who] ?? (who == Self.you && !me.isEmpty ? me : who) }
    public func isYou(_ who: String) -> Bool { names[who] == nil ? who == Self.you : names[who] == me && !me.isEmpty }
    public func shown(_ who: String) -> String { isYou(who) && !me.isEmpty ? "\(me) (You)" : plain(who) }

    /// The speakers of a conversation, in the order they first spoke.
    public static func of(_ turns: [Turn]) -> [String] { turns.map(\.who).filter { !$0.isEmpty }.unique() }

    public static func speaker(_ number: Int) -> String { numbered + "\(number)" }
    /// "Speaker 3" is 3.
    public static func number(_ who: String) -> Int? {
        who.hasPrefix(numbered) ? Int(who.dropFirst(numbered.count)) : nil
    }

    /// What one speaker said that best tells who it is: two longer sentences.
    public static func quotes(of who: String, in turns: [Turn]) -> [String] {
        let said = turns.filter { $0.who == who }.flatMap(\.sentences)
        let best = Set(said.sorted { min($0.count, 110) > min($1.count, 110) }.prefix(2))
        return said.filter(best.contains).unique()
    }
}

extension Sequence where Element: Hashable {
    /// Each element once, where it first stood.
    public func unique() -> [Element] {
        var seen: Set<Element> = []
        return filter { seen.insert($0).inserted }
    }
}
