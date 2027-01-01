import Foundation
import PumaCore

/// Puts a finished dictation into the field through the Puma keyboard (ADR 0005 §4). True only when the keyboard whose
/// dictation is finishing (`line.finishing`) shows; otherwise, or when it does not say it put the text in within
/// `Link.insertPatience`, the text goes to the clipboard.
@MainActor public final class KeyboardTyper: TextTyper {
    private let line: any KeyboardLine
    private let time: Time
    private let toClipboard: (String) -> Void
    /// Waits for the keyboard to say it put the text in; a test awaits it.
    private(set) var waiting: Task<Void, Never>?

    /// `time`: what it waits by, the system's own by default. `copy`: puts a text on the clipboard.
    public init(line: any KeyboardLine, time: Time = .system, copy: @escaping (String) -> Void) {
        self.line = line
        self.time = time
        self.toClipboard = copy
    }

    public var copiedWords: String? { "Copied. Paste to add it" }

    public func type(_ text: String) -> Bool {
        guard let id = line.finishing, let ask = line.lastAsk, ask.id == id, ask.isHere(at: Date()) else {
            toClipboard(text)
            return false
        }
        line.answer(.text(id: id, text))
        waiting?.cancel()
        waiting = Task { [weak self] in
            await self?.time.pause(Link.insertPatience)
            guard !Task.isCancelled, let self, self.line.lastAsk?.inserted != id else { return }
            self.toClipboard(text)
        }
        return true
    }

    public func copy(_ text: String) { toClipboard(text) }
}
