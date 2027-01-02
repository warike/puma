import Foundation
import PumaCore

/// The app's side of the Puma keyboard (ADR 0005): its asks drive the Mac's own dictation, a dictation ends with its
/// keyboard, and each beat says what the keyboard shows.
@MainActor public final class KeyboardBridge {
    private let app: AppModel
    private let line: any KeyboardLine
    /// Closed, ready, the ask whose dictation is open, or the last one done: `move(_:at:)` alone moves it.
    public private(set) var state = LinkState.closed
    /// Until when the app listens for the keyboard without being opened.
    public var readyUntil: ReadyEnd { state.readyUntil }
    /// The keyboard has written to the shared folder at least once, which it can only do with Full Access.
    public var hasHeardTheKeyboard: Bool { line.lastAsk != nil }
    /// The keyboard wrote lately, so it has Full Access now: its file stays when Full Access is turned off, so only a
    /// recent ask counts. The first start decides by this.
    public func hasHeardTheKeyboardLately(at now: Date = Date()) -> Bool { Link.isHeardLately(line.lastAsk, at: now) }

    /// Where the phone's input stands: iOS lets no app start it from the background, so only while it is on can the
    /// keyboard start a dictation, and while it opens the keyboard shows Puma getting ready.
    private let input: @MainActor () -> PhoneInput
    /// The name of the microphone Puma hears with, for the keyboard to show.
    private let microphone: @MainActor () -> String

    public init(app: AppModel, line: any KeyboardLine, input: @escaping @MainActor () -> PhoneInput = { .on },
                microphone: @escaping @MainActor () -> String = { "" }) {
        self.app = app
        self.line = line
        self.input = input
        self.microphone = microphone
        line.listen { [weak self] in self?.take($0) }
    }

    func take(_ ask: KeyboardAsk, at now: Date = Date()) {
        guard ask.isHere(at: now) else { return end(ask.id, at: now) }
        switch ask.act {
        case .start:
            // A second start, or the start of an ask that is done, changes nothing.
            guard state.after(.start(ask.id), at: now) != nil else { return }
            guard app.recorder.mode == .idle else { return line.answer(.closed(.busy)) }
            app.dictation.begin()
            guard app.recorder.mode == .dictating else { return line.answer(.closed(.noMicrophone)) }
            move(.start(ask.id), at: now)
            // Marked now: a dictation that ends before the next beat, when the microphone goes away, is typed to it.
            line.finishing = ask.id
            answer(at: now)
        case .finish:
            guard move(.settle(ask.id, app.preferences.readyTime), at: now) else { return }
            line.finishing = ask.id
            app.dictation.finish()
        case .cancel:
            guard move(.settle(ask.id, app.preferences.readyTime), at: now) else { return }
            line.finishing = nil
            app.dictation.cancel()
            answer(at: now)
        }
    }

    /// The person made Puma ready, by the Dictation page's round button or the keyboard's own link: the keyboard may
    /// start dictations from any app for the time chosen in Settings. Opening Puma alone does not.
    public func makeReady(at now: Date = Date()) {
        move(.makeReady(app.preferences.readyTime), at: now)
        answer(at: now)
    }

    /// The person ended the ready time from Puma: the keyboard's next tap opens Puma. A dictation already open goes on.
    public func endReady(at now: Date = Date()) {
        guard move(.endReady, at: now) else { return }
        if state.asking == nil, line.finishing == nil { line.answer(.closed(.timedOut)) }
    }

    /// Every `Link.beat`: reads the keyboard's file again, in case a bell was missed, and says what it shows.
    public func beat(at now: Date = Date()) {
        if let ask = line.lastAsk { take(ask, at: now) } else if let asking = state.asking { end(asking, at: now) }
        // The dictation ended without its tick, when the microphone went away: its text is on the way all the same, to
        // the keyboard marked as finishing since the start.
        if let asking = state.asking, app.recorder.mode != .dictating { move(.settle(asking, app.preferences.readyTime), at: now) }
        answer(at: now)
    }

    /// The one place the link moves: false where the move is refused, and nothing changes.
    @discardableResult private func move(_ event: LinkState.Event, at now: Date) -> Bool {
        guard let next = state.after(event, at: now) else { return false }
        state = next
        return true
    }

    /// The keyboard that asked is gone: its dictation is thrown away, nothing saved.
    private func end(_ id: UUID, at now: Date) {
        guard move(.settle(id, app.preferences.readyTime), at: now) else { return }
        line.finishing = nil
        app.dictation.cancel()
        answer(at: now)
    }

    /// A finished dictation waits for its keyboard: each beat says again that Puma writes it down, or its text, so the
    /// keyboard sees Puma is there. False once it is over: the keyboard put the text in or is gone, or nothing came.
    private func holds(_ id: UUID, at now: Date) -> Bool {
        if let ask = line.lastAsk, ask.id == id, ask.inserted != id, ask.isHere(at: now) {
            if let said = line.lastAnswer, case .text(let saidFor, _) = said, saidFor == id {
                line.answer(said)
                return true
            }
            if app.recorder.mode == .finishing {
                line.answer(.listening(id: id, levels: [], words: Word.join(app.recorder.live[.room] ?? []), microphone: microphone()))
                return true
            }
        }
        line.finishing = nil
        return false
    }

    private func answer(at now: Date) {
        // A dictation still open is listened to first, so `holds` never clears the mark it carries.
        if let asking = state.asking, app.recorder.mode == .dictating {
            line.answer(.listening(id: asking, levels: app.recorder.levels, words: Word.join(app.recorder.live[.room] ?? []), microphone: microphone()))
        } else if let id = line.finishing, holds(id, at: now) {
            return
        } else if readyUntil.isAfter(now) {
            switch input() {
            case .on: line.answer(.ready(until: readyUntil))
            case .opening: line.answer(.gettingReady)
            // The microphone was refused or never opened: the keyboard stops saying "Getting ready…", and its mic opens Puma.
            case .failed: line.answer(.closed(.noMicrophone))
            case .off: break
            }
        }
    }
}
