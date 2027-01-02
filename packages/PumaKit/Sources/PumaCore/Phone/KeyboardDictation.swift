import Foundation

/// One dictation of the Puma keyboard, from the tap on its mic to the text in the field (ADR 0005), one step at a time.
/// `take(_:at:)` alone moves it; `KeyboardModel` does what comes back. What the keyboard asked, what the app heard and
/// until when the app is ready live in the cases, nowhere beside them.
public enum KeyboardDictation: Equatable, Sendable {
    /// Nothing asked. `readyUntil`: the end of the ready time the app said last; nil: Puma is not ready, and a tap opens it.
    case idle(readyUntil: ReadyEnd?)
    /// The app opens its microphone: it said so, from its input's `opening`. Never set by the keyboard on its own.
    case gettingReady
    /// The keyboard asked the app to listen. `heard`: nil until the app says it listens for this ask.
    case listening(Ask, heard: Heard?)
    /// ✓ was tapped: the app writes the words down. `heard`: what it heard last, standing still.
    case writing(Ask, heard: Heard)
    /// The text for the ask went into the field, once.
    case inserted(Ask)
    case failed(Why)

    /// An ask the keyboard wrote: its id, and the end of the ready time the app last said, which the mic falls back to.
    public struct Ask: Equatable, Sendable {
        public let id: UUID
        public let readyUntil: ReadyEnd

        public init(id: UUID, readyUntil: ReadyEnd) {
            self.id = id
            self.readyUntil = readyUntil
        }
    }

    /// What the app said it hears for an ask, and with which microphone.
    public struct Heard: Equatable, Sendable {
        public let words: String
        public let levels: [Double]
        public let microphone: String

        public init(words: String, levels: [Double], microphone: String = "") {
            self.words = words
            self.levels = levels
            self.microphone = microphone
        }

        /// The same words, with the bars at rest.
        var still: Heard { Heard(words: words, levels: [], microphone: microphone) }
    }

    public enum Why: Equatable, Sendable {
        /// The app said nothing within `Link.askPatience`: Puma was opened instead.
        case noAnswer
        /// The app ended the ask: busy with the notetaker, no microphone, or gone.
        case closed(AppAnswer.Reason)
    }

    public enum Event: Equatable, Sendable {
        /// The round mic, with the id a new ask takes.
        case tap(UUID)
        /// ✓ and ✕.
        case finish, cancel
        /// What the app's line shows now (`AppLine.shown(at:)`).
        case answer(AppAnswer)
        /// `Link.askPatience` passed for this ask.
        case noAnswer(UUID)
        /// The keyboard went away with an ask open: the app ends it, or copies a text on its way.
        case hidden
    }

    public enum Effect: Equatable, Sendable {
        /// Write the keyboard's file: this act for this ask.
        case ask(DictationKey.Act, UUID)
        /// Wait `Link.askPatience` for the app to take this ask.
        case wait(UUID)
        case stopWaiting
        /// The app listens for the ask: the tap is answered.
        case heard
        /// Put the text into the field, then say it is in.
        case insert(String, UUID)
        /// Open Puma, to start listening.
        case open(Opening)
    }

    /// Why Puma is opened: it was not ready, or it did not answer a tap.
    public enum Opening: Equatable, Sendable { case notReady, noAnswer }

    /// The one place the dictation moves. A move it refuses leaves it as it was and does nothing.
    public mutating func take(_ event: Event, at now: Date) -> [Effect] {
        switch (self, event) {
        // The mic: an ask while Puma is ready, else Puma opens.
        case (.idle(let until?), .tap(let id)) where until.isAfter(now): return ask(id, until)
        case (.inserted(let done), .tap(let id)) where done.readyUntil.isAfter(now): return ask(id, done.readyUntil)
        case (.idle, .tap), (.inserted, .tap), (.failed, .tap):
            self = .idle(readyUntil: nil)
            return [.open(.notReady)]
        // ✓, ✕, and a keyboard that went away.
        // ✓ only once the app listens: before, its finish would take the start's place in the file, and start nothing.
        case (.listening(let ask, let heard?), .finish):
            self = .writing(ask, heard: heard.still)
            return [.ask(.finish, ask.id)]
        case (.listening(let ask, _), .cancel), (.listening(let ask, _), .hidden):
            self = .idle(readyUntil: ask.readyUntil)
            return [.ask(.cancel, ask.id), .stopWaiting]
        case (.writing(let ask, _), .hidden):
            self = .idle(readyUntil: ask.readyUntil)
            return [.ask(.finish, ask.id), .stopWaiting]
        // No answer to the tap.
        case (.listening(let ask, nil), .noAnswer(let id)) where id == ask.id:
            self = .failed(.noAnswer)
            return [.ask(.cancel, id), .open(.noAnswer)]
        case (_, .answer(let answer)): return take(answer)
        default: return []
        }
    }

    private mutating func ask(_ id: UUID, _ until: ReadyEnd) -> [Effect] {
        self = .listening(Ask(id: id, readyUntil: until), heard: nil)
        return [.ask(.start, id), .wait(id)]
    }

    private mutating func take(_ answer: AppAnswer) -> [Effect] {
        switch (self, answer) {
        case (.listening(let ask, let heard), .listening(let id, let levels, let words, let microphone)) where id == ask.id:
            self = .listening(ask, heard: Heard(words: words, levels: levels, microphone: microphone))
            return heard == nil ? [.heard, .stopWaiting] : []
        case (.writing(let ask, _), .listening(let id, _, let words, let microphone)) where id == ask.id:
            self = .writing(ask, heard: Heard(words: words, levels: [], microphone: microphone))
            return []
        case (.listening(let ask, _), .text(let id, let text)) where id == ask.id, (.writing(let ask, _), .text(let id, let text)) where id == ask.id:
            self = .inserted(ask)
            return [.stopWaiting, .insert(text, id)]
        // Ready before the app took the ask is an old answer: the ask stays, with the newer end.
        case (.listening(let ask, nil), .ready(let until)):
            self = .listening(Ask(id: ask.id, readyUntil: until), heard: nil)
            return []
        // Ready after the app took the ask, or after ✓: that dictation is over.
        case (.listening, .ready(let until)), (.writing, .ready(let until)):
            self = .idle(readyUntil: until)
            return [.stopWaiting]
        case (.listening, .closed(let reason)), (.writing, .closed(let reason)):
            self = .failed(.closed(reason))
            return [.stopWaiting]
        case (.idle, .ready(let until)), (.gettingReady, .ready(let until)), (.inserted, .ready(let until)), (.failed, .ready(let until)):
            self = .idle(readyUntil: until)
            return []
        case (.idle, .gettingReady), (.inserted, .gettingReady), (.failed, .gettingReady):
            self = .gettingReady
            return []
        case (.idle(_?), .closed), (.gettingReady, .closed), (.inserted, .closed):
            self = .idle(readyUntil: nil)
            return []
        // Refused: a second tap, ✓ or ✕ with nothing open, a text or words for another ask or none, a text again.
        default: return []
        }
    }

    /// The ask still open and what it says on each beat: listening asks to start, writing to finish.
    public var open: (act: DictationKey.Act, id: UUID)? {
        switch self {
        case .listening(let ask, _): (.start, ask.id)
        case .writing(let ask, _): (.finish, ask.id)
        case .idle, .gettingReady, .inserted, .failed: nil
        }
    }

    /// The ask whose text is in the field, told to the app with each ask.
    public var inserted: UUID? { if case .inserted(let ask) = self { ask.id } else { nil } }

    /// The keyboard shows the listening surface instead of its letters.
    public var isListening: Bool { open != nil }

    /// What shows on the listening surface: the words and levels the app heard, and its microphone.
    public var heard: Heard {
        switch self {
        case .listening(_, let heard?): heard
        case .writing(_, let heard): heard
        case .idle, .gettingReady, .listening(_, nil), .inserted, .failed: Heard(words: "", levels: [])
        }
    }
}
