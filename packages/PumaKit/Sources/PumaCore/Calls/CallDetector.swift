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

/// Notices calls: one app has the microphone and plays sound at the same time. Looks once every two seconds, and says
/// so once when a call starts and once when it ends.
public struct CallDetector: Sendable {
    public enum News: Sendable, Equatable { case started, ended }

    private static let looksOfSilence = 5
    /// Muting can let go of the microphone too, so only a minute without it and then using it again is a new call.
    private static let looksUntilNewCall = 30

    /// Seen once: it is a call when seen again.
    private var maybe: Int32?
    private var call: Int32?
    private var silent = 0
    private var muted = 0

    public init() {}

    public mutating func look(at apps: [AppSound]) -> News? {
        guard let call else {
            let caller = apps.first { $0.usesMicrophone && $0.plays }?.pid
            defer { maybe = caller }
            guard let caller, caller == maybe else { return nil }
            self.call = caller
            return .started
        }
        let app = apps.first { $0.pid == call }
        silent = app.map { $0.usesMicrophone || $0.plays } == true ? 0 : silent + 1
        if silent >= Self.looksOfSilence {
            self = CallDetector()
            return .ended
        }
        guard app?.usesMicrophone == true else {
            muted += 1
            return nil
        }
        defer { muted = 0 }
        return muted >= Self.looksUntilNewCall ? .started : nil
    }
}
