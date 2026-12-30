import Foundation

/// Gives the speakers of a note their names, in the transcript and in the summary.
public enum Names {
    /// Only the names that say something new: not empty, and not what the speaker is called anyway.
    public static func given(_ typed: [String: String], turns: [Turn], me: String) -> [String: String] {
        Voices.of(turns).reduce(into: [:]) { names, who in
            let name = (typed[who] ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            if !name.isEmpty, name != Voices(me: me).plain(who) { names[who] = name }
        }
    }

    public static func rename(_ note: inout Note, to names: [String: String], me: String) {
        let was = Voices(names: note.names, me: me), now = Voices(names: names, me: me), turns = note.turns ?? []
        note.names = names
        note.write(turns)
        // The summary speaks of the same people. All at once: two may have swapped names.
        let sides = Side.allCases.map(\.rawValue)
        let changed = Voices.of(turns).filter { !sides.contains(was.plain($0)) && was.plain($0) != now.plain($0) }
        for (index, who) in changed.enumerated() {
            note.summary = note.summary.map { replace(was.plain(who), with: mark(index), in: $0) }
        }
        for (index, who) in changed.enumerated() {
            note.summary = note.summary?.replacingOccurrences(of: mark(index), with: now.plain(who))
        }
    }

    /// One voice on the other side and one other person invited: that is them.
    public static func guess(_ note: inout Note, turns: [Turn]) {
        let them = Side.call.rawValue
        guard note.names?[them] == nil, let guests = note.guests, guests.count == 1, turns.contains(where: { $0.who == them }) else { return }
        note.names = (note.names ?? [:]).merging([them: guests[0]]) { $1 }
    }

    /// The names to pick from for one speaker: you, the invited, and people named before, without those already given.
    public static func choices(for who: String, typed: [String: String], from known: [String]) -> [String] {
        let text = typed[who] ?? "", taken = Set(typed.filter { $0.key != who }.values)
        let free = known.unique().filter { !$0.isEmpty && !taken.contains($0) }
        return Array(free.filter { text.isEmpty || $0.localizedCaseInsensitiveContains(text) }.prefix(4))
    }

    private static func mark(_ index: Int) -> String { "\u{1}\(index)\u{1}" }

    private static func replace(_ word: String, with other: String, in text: String) -> String {
        text.replacingOccurrences(of: "\\b\(NSRegularExpression.escapedPattern(for: word))\\b", with: other, options: .regularExpression)
    }
}
