import Foundation
import PumaCore

/// The app's side of the Puma keyboard (ADR 0005): its asks drive the Mac's own dictation, a dictation ends with its
/// keyboard, and each beat says what the keyboard shows.
@MainActor public final class KeyboardBridge {
    private let app: AppModel
    private let line: any KeyboardLine
    /// The ask whose dictation is open.
    private var asking: UUID?
    /// The last ask that was finished or thrown away: the same ask again changes nothing.
    private var done: UUID?
    /// Until when the app listens for the keyboard without being opened.
    public private(set) var readyUntil = ReadyEnd.at(.distantPast)
    /// The keyboard has written to the shared folder at least once, which it can only do with Full Access.
    public var hasHeardTheKeyboard: Bool { line.lastAsk != nil }
    /// The keyboard wrote lately, so it has Full Access now: its file stays when Full Access is turned off, so only a
    /// recent ask counts. The first start decides by this.
    public func hasHeardTheKeyboardLately(at now: Date = Date()) -> Bool { Link.isHeardLately(line.lastAsk, at: now) }

    /// The phone's input is on: iOS lets no app start it from the background, so only then can the keyboard start one.
    private let inputIsOn: @MainActor () -> Bool

    public init(app: AppModel, line: any KeyboardLine, inputIsOn: @escaping @MainActor () -> Bool = { true }) {
        self.app = app
        self.line = line
        self.inputIsOn = inputIsOn
        line.listen { [weak self] in self?.take($0) }
    }

    func take(_ ask: KeyboardAsk, at now: Date = Date()) {
        guard ask.isHere(at: now) else { return end(ask.id) }
        guard ask.id != done else { return }
        switch ask.act {
        case .start:
            guard asking == nil else { return }
            guard app.recorder.mode == .idle else { return line.answer(.closed(.busy)) }
            app.dictation.begin()
            guard app.recorder.mode == .dictating else { return line.answer(.closed(.noMicrophone)) }
            asking = ask.id
            // Marked now: a dictation that ends before the next beat, when the microphone goes away, is typed to it.
            line.finishing = ask.id
            answer(at: now)
        case .finish:
            guard asking == ask.id else { return }
            settle(ask.id, at: now)
            line.finishing = ask.id
            app.dictation.finish()
        case .cancel:
            guard asking == ask.id else { return }
            settle(ask.id, at: now)
            line.finishing = nil
            app.dictation.cancel()
            answer(at: now)
        }
    }

    /// The person made Puma ready, by the Dictation page's round button or the keyboard's own link: the keyboard may
    /// start dictations from any app for the time chosen in Settings. Opening Puma alone does not.
    public func makeReady(at now: Date = Date()) {
        readyUntil = max(readyUntil, app.preferences.readyTime.untilAfterPress(at: now))
        answer(at: now)
    }

    /// The person ended the ready time from Puma: the keyboard's next tap opens Puma. A dictation already open goes on.
    public func endReady(at now: Date = Date()) {
        guard readyUntil.isAfter(now) else { return }
        readyUntil = .at(now)
        if asking == nil, line.finishing == nil { line.answer(.closed(.timedOut)) }
    }

    /// Every `Link.beat`: reads the keyboard's file again, in case a bell was missed, and says what it shows.
    public func beat(at now: Date = Date()) {
        if let ask = line.lastAsk { take(ask, at: now) } else if let asking { end(asking) }
        // The dictation ended without its tick, when the microphone went away: its text is on the way all the same, to
        // the keyboard marked as finishing since the start.
        if let asking, app.recorder.mode != .dictating { settle(asking, at: now) }
        answer(at: now)
    }

    /// The keyboard that asked is gone: its dictation is thrown away, nothing saved.
    private func end(_ id: UUID) {
        guard asking == id else { return }
        let now = Date()
        settle(id, at: now)
        line.finishing = nil
        app.dictation.cancel()
        answer(at: now)
    }

    private func settle(_ id: UUID, at now: Date) {
        asking = nil
        done = id
        readyUntil = app.preferences.readyTime.untilAfterDictation(at: now)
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
                line.answer(.listening(id: id, levels: [], words: Word.join(app.recorder.live[.room] ?? [])))
                return true
            }
        }
        line.finishing = nil
        return false
    }

    private func answer(at now: Date) {
        // A dictation still open is listened to first, so `holds` never clears the mark it carries.
        if let asking, app.recorder.mode == .dictating {
            line.answer(.listening(id: asking, levels: app.recorder.levels, words: Word.join(app.recorder.live[.room] ?? [])))
        } else if let id = line.finishing, holds(id, at: now) {
            return
        } else if readyUntil.isAfter(now), inputIsOn() {
            line.answer(.ready(until: readyUntil))
        }
    }
}
