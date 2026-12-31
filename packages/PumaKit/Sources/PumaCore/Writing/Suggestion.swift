import Foundation

/// The question the ask bar offers: a few short words on its chip, and the whole question it sends to the writer.
public struct Suggestion: Equatable, Sendable {
    public let label: String
    public let question: String

    public init(_ label: String, asks question: String? = nil) {
        self.label = label
        self.question = question ?? label
    }

    public static let missed = Suggestion("What did I miss?")
    public static let followUp = Suggestion("Follow-up email", asks: "Write a follow-up email")
    public static let myPoints = Suggestion("Sum up my points")
    public static let promised = Suggestion("What did I promise?")

    /// What fits a note: while it records, what was missed; where only you speak, your own points, since an email to
    /// nobody makes no sense; otherwise an email to the others.
    public static func about(_ note: Note, isRecording: Bool) -> Suggestion {
        isRecording ? .missed : note.isOnlyYou ? .myPoints : .followUp
    }
}

extension Note {
    /// Only you speak in it, and nobody was invited. A note from before turns were kept does not say who spoke.
    public var isOnlyYou: Bool {
        (guests ?? []).isEmpty && !shownTurns.isEmpty && shownTurns.allSatisfy { $0.who == Side.room.rawValue }
    }
}
