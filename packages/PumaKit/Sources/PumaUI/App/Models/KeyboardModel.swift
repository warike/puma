import Foundation
import Observation
import PumaCore

/// The Puma keyboard's side (ADR 0005): it asks, shows what the app says, and puts a text in once, only for its own ask.
/// Where the dictation stands is one `KeyboardDictation`, which `move(_:)` alone moves.
@MainActor @Observable public final class KeyboardModel {
    public private(set) var dictation = KeyboardDictation.idle(readyUntil: nil)
    /// Puts the text into the field the person types in.
    @ObservationIgnored public var onInsert: (String) -> Void = { _ in }
    /// Opens Puma on its notes, from the mark on the keyboard's bar.
    @ObservationIgnored public var onOpenPuma: () -> Void = {}

    @ObservationIgnored private let link: any AppLink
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

    /// The round mic: starts a dictation while Puma is ready, else opens it.
    public func tapMic() { move(.tap(UUID())) }

    /// ✓: the text goes into the field.
    public func finish() {
        move(.finish)
        if case .writing = dictation { Signposts.begin(.finishToText) }
    }

    /// ✕: thrown away.
    public func cancel() { move(.cancel) }

    /// The mark on the bar: Puma, on its notes.
    public func openPuma() { onOpenPuma() }

    /// The keyboard went away or came back; the app ends a dictation whose keyboard is gone.
    public func show(_ isShowing: Bool) {
        self.isShowing = isShowing
        if isShowing {
            listen()
        } else {
            move(.hidden)
            link.stopListening()
        }
    }

    /// Every `Link.beat`: the open ask again, so the app knows this keyboard is still here; and what the app said.
    public func beat() {
        if let open = dictation.open { say(open.act, open.id) }
        if let line = link.line { read(line) }
    }

    private func listen() {
        link.listen { [weak self] in self?.read($0) }
        if let line = link.line { read(line) }
    }

    private func read(_ line: AppLine) { move(.answer(line.shown(at: time.now()))) }

    /// The one place the dictation moves; what the move asks for is done here.
    private func move(_ event: KeyboardDictation.Event) {
        for effect in dictation.take(event, at: time.now()) { perform(effect) }
    }

    private func perform(_ effect: KeyboardDictation.Effect) {
        switch effect {
        case .ask(let act, let id): say(act, id)
        case .wait(let id):
            Signposts.begin(.micToListening)
            waiting?.cancel()
            waiting = Task { [weak self] in
                await self?.time.pause(Link.askPatience)
                guard !Task.isCancelled else { return }
                self?.move(.noAnswer(id))
            }
        case .stopWaiting: waiting?.cancel()
        case .heard: Signposts.end(.micToListening)
        case .insert(let text, let id):
            onInsert(text)
            Signposts.end(.finishToText)
            say(.finish, id)
        case .open(let why):
            // The tap is answered by Puma opening, not by listening: its interval ends under that name.
            if why == .noAnswer { Signposts.end(.micToListening, as: .pumaOpened) }
            link.open()
        }
    }

    private func say(_ act: DictationKey.Act, _ id: UUID) {
        link.ask(KeyboardAsk(id: id, act: act, isShowing: isShowing, beat: Date(), inserted: dictation.inserted))
    }
}
