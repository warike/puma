/// What a recording is for. It decides how its end is read.
public enum Purpose: Sendable {
    /// Pasted as soon as the key is let go.
    case dictation
    /// A meeting: its note is read again with all of its context (ADR 0003).
    case call

    /// Whether the words heard live are the final text. Only a dictation's, and only when both checks of the language
    /// agree with the one they were read in: the check of its first minute heard that one alone, and the recording is
    /// not clearly in a language outside the chosen. A call's note always comes from the accurate pass.
    public func keepsLiveWords(readIn code: String, plan: AccuratePlan, other: String?) -> Bool {
        switch self {
        case .dictation: other == nil && plan.spoken.map(\.code) == [code]
        case .call: false
        }
    }

    /// The words at the end: the live ones, with the sentence still open read to its end by `finishLive`, when they are
    /// kept; else the accurate pass's. Only the one that is used is read.
    public func finalWords(readIn code: String, plan: AccuratePlan, other: String?, finishLive: () -> [Word], accurate: () -> [Word]) -> [Word] {
        keepsLiveWords(readIn: code, plan: plan, other: other) ? finishLive().map { $0.marked(unsure: false) } : accurate()
    }
}
