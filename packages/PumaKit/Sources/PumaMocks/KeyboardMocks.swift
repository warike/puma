import Foundation
import PumaCore

/// The keyboard, played by hand: each ask reaches the app at once; the app's answers are kept.
public final class HandKeyboard: KeyboardLine {
    public private(set) var lastAsk: KeyboardAsk?
    public private(set) var answers: [AppAnswer] = []
    public var finishing: UUID?
    public var lastAnswer: AppAnswer? { answers.last }
    private var onAsk: (@MainActor (KeyboardAsk) -> Void)?

    public init() {}

    public func listen(_ onAsk: @escaping @MainActor (KeyboardAsk) -> Void) { self.onAsk = onAsk }
    public func answer(_ answer: AppAnswer) { answers.append(answer) }

    public func ask(_ ask: KeyboardAsk) {
        lastAsk = ask
        onAsk?(ask)
    }

    /// The keyboard wrote, and its bell was missed.
    public func write(_ ask: KeyboardAsk) { lastAsk = ask }
}

/// The app, played by hand: what it says reaches the keyboard at once; the keyboard's asks are kept.
public final class HandApp: AppLink {
    public private(set) var line: AppLine?
    public private(set) var asks: [KeyboardAsk] = []
    public private(set) var opened = 0
    private var onLine: (@MainActor (AppLine) -> Void)?

    public init() {}

    public func listen(_ onLine: @escaping @MainActor (AppLine) -> Void) { self.onLine = onLine }
    public func ask(_ ask: KeyboardAsk) { asks.append(ask) }
    public func open() { opened += 1 }
    public func stopListening() { onLine = nil }

    public func say(_ answer: AppAnswer, beat: Date = Date()) {
        line = AppLine(answer: answer, beat: beat)
        onLine?(AppLine(answer: answer, beat: beat))
    }
}
