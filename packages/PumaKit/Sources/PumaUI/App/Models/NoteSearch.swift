import Foundation
import Observation
import PumaCore

/// The search of the notes on the iPhone and the iPad: closed, or open with what is typed and the notes found for it.
/// It finds them as the Mac's question about every meeting does (`MeetingSearch`, ADR 0002). On many notes that reads
/// every transcript, longer than a frame, so it runs away from the main thread, and what comes back for older words is
/// dropped.
@MainActor @Observable public final class NoteSearch {
    /// A note found: which one, and the words around what was typed where it was said.
    public struct Hit: Equatable, Sendable, Identifiable {
        public let id: UUID
        public let glimpse: String?
    }

    /// The one machine of the search. `hits` were found for `answered`, which stays behind `text` while a newer search
    /// runs, so the last results stay on the screen until the next ones come.
    public enum Stage: Equatable, Sendable {
        case closed
        case open(text: String, hits: [Hit], answered: String)

        public enum Move: Equatable, Sendable { case open, type(String), found([Hit], for: String), close }

        /// Where `move` takes the search; nil: it is refused and nothing changes. Words with nothing to search for are
        /// answered at once, with nothing; results count only for the words typed now.
        func after(_ move: Move) -> Self? {
            switch (self, move) {
            case (.closed, .open): .open(text: "", hits: [], answered: "")
            case (.open(_, let hits, let answered), .type(let text)):
                MeetingSearch.terms(text).isEmpty ? .open(text: text, hits: [], answered: text) : .open(text: text, hits: hits, answered: answered)
            case (.open(let text, _, _), .found(let hits, let words)): words == text ? .open(text: text, hits: hits, answered: text) : nil
            case (.open, .close): .closed
            case (.open, .open), (.closed, _): nil
            }
        }
    }

    public private(set) var stage = Stage.closed
    @ObservationIgnored private let notes: @MainActor () -> [Note]
    /// The search that runs now; a test awaits it.
    @ObservationIgnored private(set) var finding: Task<Void, Never>?

    /// `notes`: every note that can be found, the newest first.
    init(notes: @escaping @MainActor () -> [Note]) { self.notes = notes }

    public var isOpen: Bool { stage != .closed }

    public var text: String {
        guard case .open(let text, _, _) = stage else { return "" }
        return text
    }

    public var hits: [Hit] {
        guard case .open(_, let hits, _) = stage else { return [] }
        return hits
    }

    /// A note found and still kept, with the words around what was typed.
    public struct Found: Identifiable {
        public let note: Note
        public let glimpse: String?
        public var id: UUID { note.id }
    }

    /// The notes found, the best first, but those deleted since.
    public var found: [Found] {
        let hits = hits
        guard !hits.isEmpty else { return [] }
        let kept = Dictionary(notes().map { ($0.id, $0) }) { first, _ in first }
        return hits.compactMap { hit in kept[hit.id].map { Found(note: $0, glimpse: hit.glimpse) } }
    }

    /// Words were typed: the picture that explains the search gives way to what is found.
    public var hasWords: Bool { !MeetingSearch.terms(text).isEmpty }

    /// A search for the words typed now still runs: what shows was found for older ones.
    public var isLooking: Bool {
        guard case .open(let text, _, let answered) = stage else { return false }
        return text != answered
    }

    public func open() { move(.open) }

    public func close() {
        finding?.cancel()
        move(.close)
    }

    public func type(_ text: String) {
        let before = stage
        move(.type(text))
        guard stage != before, case .open(let now, _, let answered) = stage else { return }
        finding?.cancel()
        guard now != answered else { return }
        let notes = notes()
        finding = Task { [weak self] in
            let hits = await Self.find(now, in: notes)
            guard !Task.isCancelled else { return }
            self?.move(.found(hits, for: now))
        }
    }

    @concurrent private static func find(_ text: String, in notes: [Note]) async -> [Hit] {
        MeetingSearch(text).found(notes).map { Hit(id: $0.note.id, glimpse: $0.glimpse) }
    }

    /// The one place the search moves.
    private func move(_ move: Stage.Move) {
        guard let next = stage.after(move), next != stage else { return }
        stage = next
    }

    isolated deinit { finding?.cancel() }
}
