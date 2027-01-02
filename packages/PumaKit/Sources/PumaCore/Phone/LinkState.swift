import Foundation

/// The app's side of the link to the Puma keyboard (ADR 0005), one state at a time: closed, ready until a time, a
/// dictation asked by one ask, or that ask done. `after(_:at:)` says where a move leads; `KeyboardBridge` alone moves it.
public enum LinkState: Equatable, Sendable {
    /// Puma has not been made ready: it takes an ask all the same, but says no ready time.
    case closed
    case ready(until: ReadyEnd)
    /// The dictation of this ask is open.
    case asking(UUID, readyUntil: ReadyEnd)
    /// This ask was finished, thrown away or ended with its keyboard: the same ask again changes nothing.
    case done(UUID, readyUntil: ReadyEnd)

    public enum Event: Equatable, Sendable {
        /// The person made Puma ready, by the Dictation page's round button or the keyboard's own link: the keyboard may
        /// start dictations for the time chosen in Settings. Opening Puma alone does not.
        case makeReady(ReadyTime)
        /// The person ended the ready time from Puma: the keyboard's next tap opens Puma. A dictation already open goes on.
        case endReady
        /// A dictation started for this ask.
        case start(UUID)
        /// This ask's dictation ended: ✓, ✕, its keyboard gone, or the microphone lost. Puma stays ready for the time
        /// chosen in Settings after it.
        case settle(UUID, ReadyTime)
    }

    /// Where `event` leads at `now`, or nil where it is refused: a second start, a start of an ask that is done, an end
    /// of an ask that is not the one open, or an end of a ready time that is over.
    public func after(_ event: Event, at now: Date) -> LinkState? {
        switch (self, event) {
        case (.closed, .makeReady(let time)), (.ready, .makeReady(let time)): return .ready(until: max(readyUntil, time.untilAfterPress(at: now)))
        case (.asking(let id, _), .makeReady(let time)): return .asking(id, readyUntil: max(readyUntil, time.untilAfterPress(at: now)))
        case (.done(let id, _), .makeReady(let time)): return .done(id, readyUntil: max(readyUntil, time.untilAfterPress(at: now)))
        case (.ready(let until), .endReady) where until.isAfter(now): return .ready(until: .at(now))
        case (.asking(let id, let until), .endReady) where until.isAfter(now): return .asking(id, readyUntil: .at(now))
        case (.done(let id, let until), .endReady) where until.isAfter(now): return .done(id, readyUntil: .at(now))
        case (.closed, .start(let id)), (.ready, .start(let id)): return .asking(id, readyUntil: readyUntil)
        case (.done(let last, _), .start(let id)) where id != last: return .asking(id, readyUntil: readyUntil)
        case (.asking(let id, _), .settle(let ended, let time)) where id == ended: return .done(id, readyUntil: time.untilAfterDictation(at: now))
        default: return nil
        }
    }

    /// Until when the app listens for the keyboard without being opened.
    public var readyUntil: ReadyEnd {
        switch self {
        case .closed: .at(.distantPast)
        case .ready(let until), .asking(_, let until), .done(_, let until): until
        }
    }

    /// The ask whose dictation is open.
    public var asking: UUID? { if case .asking(let id, _) = self { id } else { nil } }
}
