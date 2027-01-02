import Foundation
import Observation
import PumaCore

/// The Puma keyboard's side (ADR 0005): it asks, shows what the app says, and puts a text in once, only for its own ask.
@MainActor @Observable public final class KeyboardModel {
    /// `since`: when the dictation on show began to be heard, by the keyboard's own clock.
    public enum State: Equatable { case closed, ready(until: ReadyEnd), listening(levels: [Double], words: String, since: Date) }
    /// The keys that type into the field without Puma.
    public enum HostKey { case next, space, delete, newLine }

    public private(set) var state = State.closed
    /// Puts the text into the field the person types in.
    @ObservationIgnored public var onInsert: (String) -> Void = { _ in }
    /// Does what a key of the host's own keyboard does.
    @ObservationIgnored public var onKey: (HostKey) -> Void = { _ in }

    @ObservationIgnored private let link: any AppLink
    /// The ask of this keyboard that waits for its text.
    @ObservationIgnored private var asking: UUID?
    /// What this keyboard last said about `asking`: each beat says it again.
    @ObservationIgnored private var lastAct = DictationKey.Act.start
    /// The ask the app said it listens for.
    @ObservationIgnored private var heard: UUID?
    @ObservationIgnored private var inserted: UUID?
    /// The end of the ready time the app said last.
    @ObservationIgnored private var readyUntil: ReadyEnd?
    /// The keyboard is on screen: told to the app with each ask, which ends a dictation whose keyboard is gone. Whether
    /// it shows is the host's to say (`show(_:)`), whatever step the dictation is at.
    @ObservationIgnored private var isShowing = true
    @ObservationIgnored private let time: Time
    /// Waits `Link.askPatience` for the app to say it listens; a test awaits it.
    @ObservationIgnored private(set) var waiting: Task<Void, Never>?
    @ObservationIgnored private var beating: Task<Void, Never>?

    /// `time`: what it waits by, the system's own by default.
    public init(link: any AppLink, time: Time = .system) {
        Signposts.begin(.keyboardLoad)
        self.link = link
        self.time = time
        listen()
    }

    isolated deinit {
        waiting?.cancel()
        beating?.cancel()
    }

    /// Beats every `Link.beat` while the keyboard shows.
    public func start() {
        guard beating == nil else { return }
        beating = every(Link.beat) { [weak self] in self?.beat() }
    }

    public func press(_ key: HostKey) {
        Signposts.begin(.keyPress)
        onKey(key)
        Signposts.end(.keyPress)
    }

    public var isRecording: Bool { if case .listening = state { asking != nil } else { false } }

    /// The round mic: opens the app when it does not listen, else starts a dictation.
    public func tapMic() {
        guard state != .closed else { return link.open() }
        guard asking == nil else { return }
        Signposts.begin(.micToListening)
        let id = UUID()
        asking = id
        say(.start, id)
        waiting?.cancel()
        waiting = Task { [weak self] in
            await self?.time.pause(Link.askPatience)
            guard !Task.isCancelled, let self, self.asking == id, self.heard != id else { return }
            self.asking = nil
            self.link.open()
        }
    }

    /// ✓: the text goes into the field.
    public func finish() {
        guard let asking else { return }
        Signposts.begin(.finishToText)
        say(.finish, asking)
    }

    /// ✕: thrown away.
    public func cancel() {
        guard let asking else { return }
        say(.cancel, asking)
        self.asking = nil
        waiting?.cancel()
    }

    /// The keyboard went away or came back; the app ends a dictation whose keyboard is gone.
    public func show(_ isShowing: Bool) {
        self.isShowing = isShowing
        if let asking { say(lastAct, asking) }
        if isShowing { listen() } else { link.stopListening() }
    }

    /// Every `Link.beat` while a dictation is open, so the app knows this keyboard is still here; and what the app said.
    public func beat() {
        if let asking { say(lastAct, asking) }
        if let line = link.line { read(line) }
    }

    private func listen() {
        link.listen { [weak self] in self?.read($0) }
        if let line = link.line { read(line) }
    }

    private func say(_ act: DictationKey.Act, _ id: UUID) {
        if id == asking { lastAct = act }
        link.ask(KeyboardAsk(id: id, act: act, isShowing: isShowing, beat: Date(), inserted: inserted))
    }

    private func read(_ line: AppLine) {
        let now = time.now()
        switch line.shown(at: now) {
        case .text(let id, let text):
            guard id == asking, id != inserted else { return }
            inserted = id
            asking = nil
            onInsert(text)
            Signposts.end(.finishToText)
            say(.finish, id)
            // The text is in: the mic comes back now, not at the app's next answer, but only until the time the app
            // itself said it is ready. The keyboard makes up none: past it, a tap opens Puma.
            state = readyUntil.flatMap { $0.isAfter(now) ? .ready(until: $0) : nil } ?? .closed
        case .ready(let until):
            readyUntil = until
            // Ready after the app took this ask, or after the tick or the cross: that dictation is over.
            if asking != nil, heard == asking || lastAct != .start {
                asking = nil
                waiting?.cancel()
            }
            state = .ready(until: until)
        case .listening(let id, let levels, let words):
            if id == asking, heard != id {
                heard = id
                Signposts.end(.micToListening)
            }
            // Heard since the app first said it listens, by the keyboard's own clock; each beat after keeps that time.
            let since = if case .listening(_, _, let began) = state { began } else { now }
            state = .listening(levels: levels, words: words, since: since)
        case .closed:
            asking = nil
            waiting?.cancel()
            state = .closed
        }
    }
}
