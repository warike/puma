import Foundation

/// The app's side of the link to the Puma keyboard (ADR 0005), one state at a time: closed, ready until a time, a
/// dictation asked by one ask, or that ask done. `after(_:at:)` says where a move leads; `KeyboardBridge` alone moves it.
public enum LinkState: Equatable, Sendable {
    /// Puma has not been woken: it takes an ask all the same, but says no ready time.
    case closed
    case ready(until: Date)
    /// The dictation of this ask is open.
    case asking(UUID, readyUntil: Date)
    /// This ask was finished, thrown away or ended with its keyboard: the same ask again changes nothing.
    case done(UUID, readyUntil: Date)

    public enum Event: Equatable, Sendable {
        /// Puma came to the front: the keyboard may start dictations for `Link.ready` from now.
        case wake
        /// A dictation started for this ask.
        case start(UUID)
        /// This ask's dictation ended: ✓, ✕, its keyboard gone, or the microphone lost.
        case settle(UUID)
    }

    /// Where `event` leads at `now`, or nil where it is refused: a second start, a start of an ask that is done, or an
    /// end of an ask that is not the one open.
    public func after(_ event: Event, at now: Date) -> LinkState? {
        let woken = max(readyUntil, now.addingTimeInterval(Link.ready))
        switch (self, event) {
        case (.closed, .wake), (.ready, .wake): return .ready(until: woken)
        case (.asking(let id, _), .wake): return .asking(id, readyUntil: woken)
        case (.done(let id, _), .wake): return .done(id, readyUntil: woken)
        case (.closed, .start(let id)), (.ready, .start(let id)): return .asking(id, readyUntil: readyUntil)
        case (.done(let last, _), .start(let id)) where id != last: return .asking(id, readyUntil: readyUntil)
        case (.asking(let id, _), .settle(let ended)) where id == ended: return .done(id, readyUntil: now.addingTimeInterval(Link.ready))
        default: return nil
        }
    }

    /// Until when the app listens for the keyboard without being opened.
    public var readyUntil: Date {
        switch self {
        case .closed: .distantPast
        case .ready(let until), .asking(_, let until), .done(_, let until): until
        }
    }

    /// The ask whose dictation is open.
    public var asking: UUID? { if case .asking(let id, _) = self { id } else { nil } }
}
