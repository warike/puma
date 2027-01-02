/// What a note's summary page shows, the Mac's and the phone's alike.
public enum SummaryStage: Equatable, Sendable {
    /// A writer is at it: what it wrote so far, empty until its first words.
    case writing(draft: String)
    /// It is written when the meeting ends.
    case afterTheMeeting
    case written(String)
    /// There is none: why the last try failed, if it did.
    case missing(trouble: String?)
    /// The transcript is being made ready, and nobody is chosen to write.
    case waiting
}
