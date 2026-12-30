import Foundation

/// What the dictation key does: hold it to talk, or tap it to start and tap it again to finish.
public struct DictationKey: Sendable {
    public enum Act: Sendable, Equatable { case start, finish, cancel }

    private struct Press { let at: Date, started: Bool }
    private var press: Press?

    public init() {}

    public mutating func down(isDictating: Bool, at now: Date = Date()) -> Act? {
        press = Press(at: now, started: !isDictating)
        return isDictating ? nil : .start
    }

    public mutating func up(isDictating: Bool, at now: Date = Date()) -> Act? {
        guard let press else { return nil }
        self.press = nil
        return isDictating && (!press.started || now.timeIntervalSince(press.at) > 0.4) ? .finish : nil
    }

    /// The key turned out to be part of fn and an arrow, or the like: undo only what this press did.
    public mutating func chord(at now: Date = Date()) -> Act? {
        guard let press, !press.started || now.timeIntervalSince(press.at) < 1 else { return nil }
        self.press = nil
        return press.started ? .cancel : nil
    }
}
