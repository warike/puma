import Foundation

extension Sound {
    /// Keeps sound in place by when it was heard. A source can pause: a microphone is swapped, or starts late; that
    /// time is filled with silence at once. Sound that only arrives late was heard on time, and gets none. Losses too
    /// short to fill at once are added up, and paid back in a pause once they pass a quarter of a second, so a long
    /// call keeps its time and no word is cut.
    public struct Clock: Sendable {
        /// When the sound so far ended, by the clock of the source: the next sound is due then.
        private var due: Date
        /// Time missed and not yet filled, in samples. Less than nothing when the source ran a little ahead.
        private var owed = 0

        public init(began: Date) { due = began }

        /// The silence to put into `chunk`, heard at `heardAt`, and where in it.
        public mutating func place(_ chunk: [Float], heardAt: Date) -> (silence: Int, at: Int) {
            let missing = Int((heardAt.timeIntervalSince(due) * Double(rate)).rounded())
            due = heardAt + seconds(chunk.count)
            owed += missing
            let dropped = missing > rate / 4
            guard owed > 0, dropped || owed > rate / 4 && loudness(chunk) <= voice else { return (0, 0) }
            defer { owed = 0 }
            return (owed, dropped ? 0 : chunk.count / 2)
        }
    }
}
