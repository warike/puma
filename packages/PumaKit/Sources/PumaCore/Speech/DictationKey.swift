import Foundation

/// What the dictation key does: hold it to talk, or tap it to start and tap it again to finish.
public struct DictationKey: Sendable {
    public enum Act: String, Codable, Sendable, Equatable { case start, finish, cancel }

    /// The key that is down: it started a dictation then, or it came while one was running.
    private enum Press: Sendable { case started(at: Date), during }
    private var press: Press?

    public init() {}

    public mutating func down(isDictating: Bool, at now: Date = Date()) -> Act? {
        press = isDictating ? .during : .started(at: now)
        return isDictating ? nil : .start
    }

    public mutating func up(isDictating: Bool, at now: Date = Date()) -> Act? {
        guard let press else { return nil }
        self.press = nil
        guard isDictating else { return nil }
        switch press {
        case .during: return .finish
        case .started(let at): return now.timeIntervalSince(at) > 0.4 ? .finish : nil
        }
    }

    /// The key turned out to be part of fn and an arrow, or the like: undo only what this press did.
    public mutating func chord(at now: Date = Date()) -> Act? {
        guard let press else { return nil }
        if case .started(let at) = press, now.timeIntervalSince(at) >= 1 { return nil }
        self.press = nil
        guard case .started = press else { return nil }
        return .cancel
    }
}
