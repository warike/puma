import Foundation

/// Another app that uses sound right now.
public struct AppSound: Sendable, Equatable {
    public let pid: Int32
    public let usesMicrophone: Bool
    public let plays: Bool

    public init(pid: Int32, usesMicrophone: Bool, plays: Bool) {
        self.pid = pid
        self.usesMicrophone = usesMicrophone
        self.plays = plays
    }
}

/// Notices calls: one app has the microphone and plays sound at the same time. Told what apps use sound each time it
/// changes, and says so once when a call starts and once when it ends. Its rules take time: when one is waiting, `wake`
/// says when to look again with nothing new; when none is, nothing needs to look at all.
public struct CallDetector: Sendable {
    public enum News: Sendable, Equatable { case started, ended }
    public typealias Instant = ContinuousClock.Instant

    /// Seen this long, it is a call.
    static let seenFor = Duration.seconds(2)
    static let silenceThatEnds = Duration.seconds(10)
    /// Muting can let go of the microphone too, so only a minute without it and then using it again is a new call.
    static let mutedForNewCall = Duration.seconds(60)

    private enum State: Sendable, Equatable {
        case none
        /// An app that may be in a call, since then.
        case maybe(Int32, since: Instant)
        /// `silent`: since then the app used no sound at all. `muted`: since then it had no microphone.
        case call(Int32, silent: Instant?, muted: Instant?)
    }

    private var state = State.none

    public init() {}

    /// When to look again, with the same apps; nil: only when they change.
    public var wake: Instant? {
        switch state {
        case .none, .call(_, silent: nil, _): nil
        case .maybe(_, let since): since + Self.seenFor
        case .call(_, silent: let silent?, _): silent + Self.silenceThatEnds
        }
    }

    public mutating func look(at apps: [AppSound], at now: Instant) -> News? {
        switch state {
        case .none, .maybe:
            guard let caller = apps.first(where: { $0.usesMicrophone && $0.plays })?.pid else {
                state = .none
                return nil
            }
            guard case .maybe(caller, let since) = state else {
                state = .maybe(caller, since: now)
                return nil
            }
            guard now - since >= Self.seenFor else { return nil }
            state = .call(caller, silent: nil, muted: nil)
            return .started
        case .call(let call, let silent, let muted):
            let app = apps.first { $0.pid == call }
            let silence = app.map { $0.usesMicrophone || $0.plays } == true ? nil : silent ?? now
            if let silence, now - silence >= Self.silenceThatEnds {
                state = .none
                return .ended
            }
            guard app?.usesMicrophone == true else {
                state = .call(call, silent: silence, muted: muted ?? now)
                return nil
            }
            state = .call(call, silent: silence, muted: nil)
            return muted.map { now - $0 >= Self.mutedForNewCall } == true ? .started : nil
        }
    }
}
