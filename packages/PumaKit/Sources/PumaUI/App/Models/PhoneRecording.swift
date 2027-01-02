import Foundation
import PumaCore

extension PhoneApp {
    /// Where the phone's notetaker stands, the one machine of its sheet: nothing is recorded; a note is recorded, with its
    /// sheet up or pulled down into the black bar; it stopped and the last of it is written; or only a few words were
    /// heard, and the page asks whether it was started by mistake. The notetaker's news and the person's hand move it.
    public enum Recording: Equatable, Sendable {
        case none
        case recording(UUID, Sheet)
        case writing(UUID)
        case mistaken(UUID)

        /// The recording sheet: up over the page, or pulled down into the black bar over the tabs.
        public enum Sheet: Equatable, Sendable { case up, bar }

        enum Move: Equatable, Sendable {
            /// What the notetaker says became of its note.
            case news(NotetakerModel.News)
            /// The sheet is pulled down, or the black bar is tapped.
            case pull, open
            /// Keep or Discard, under "Started by mistake?".
            case answered
        }

        /// Where `move` takes it; nil: it is refused and nothing changes. The news of a note counts only for that note,
        /// and a note begins only when none records.
        func after(_ move: Move) -> Self? {
            switch (self, move) {
            case (.none, .news(.began(let id))), (.writing, .news(.began(let id))), (.mistaken, .news(.began(let id))): .recording(id, .up)
            case (.recording(let id, .up), .pull): .recording(id, .bar)
            case (.recording(let id, .bar), .open): .recording(id, .up)
            case (.recording(let id, _), .news(.stopped(let stopped))) where stopped == id: .writing(id)
            case (.writing(let id), .news(.done(let done))) where done == id: Self.none
            case (.writing(let id), .news(.empty(let empty))) where empty == id: Self.none
            case (.writing(let id), .news(.short(let short))) where short == id: .mistaken(id)
            case (.mistaken, .answered): Self.none
            default: nil
            }
        }

        /// The note it is about, in every case but none.
        public var note: UUID? {
            switch self {
            case .none: nil
            case .recording(let id, _), .writing(let id), .mistaken(let id): id
            }
        }
    }
}
