import PumaCore

extension PhoneApp {
    /// Why the Summary page of the note on the screen cannot write one now, said in one short line where the button
    /// would stand; the button shows only when nothing stands in the way.
    public enum SummaryWait: Equatable, Sendable {
        /// Nothing on this phone can write: it has no Apple Intelligence.
        case noWriter
        /// Apple Intelligence was turned off since the phone chose it.
        case writerOff
        /// Fewer words than a writer needs, said or written under My thoughts.
        case tooFewWords

        public var words: String {
            switch self {
            case .noWriter: "Nothing on this phone can write a summary: it needs Apple Intelligence."
            case .writerOff: "Needs Apple Intelligence, which is off. Turn it on in Settings, Apple Intelligence & Siri."
            case .tooFewWords: "Only a few words were captured: too few for a summary."
            }
        }
    }

    /// Nil: Write the summary can be pressed.
    public var summaryWait: SummaryWait? {
        guard let writer = app.preferences.writer else { return .noWriter }
        guard app.isReady(writer) else { return .writerOff }
        return app.meeting.hasSomethingToRead ? nil : .tooFewWords
    }
}
