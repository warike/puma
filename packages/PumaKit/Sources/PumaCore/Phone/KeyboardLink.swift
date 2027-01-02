import Foundation

/// How the Puma keyboard and the app keep in touch (ADR 0005): each writes its own file and beats while it counts.
public enum Link {
    /// How often each side writes its beat while it counts.
    public static let beat = Duration.seconds(2)
    /// A beat older than this, or this far in the future, is gone.
    public static let stale: TimeInterval = 5
    /// A tap that gets no answer in this time opens the app.
    public static let askPatience: TimeInterval = 1
    /// A text the keyboard does not say it put in within this time goes to the clipboard too.
    public static let insertPatience: TimeInterval = 1
    /// How long the microphone stays on after the last dictation.
    public static let ready: TimeInterval = 300
    /// A keyboard's ask this recent shows it has Full Access now; an older one may be from before it was turned off.
    public static let heardLately: TimeInterval = 600

    /// The keyboard's last ask is recent enough to show it has Full Access now, and not from the future: the keyboard
    /// and the app read one clock, so no slack is given.
    public static func isHeardLately(_ ask: KeyboardAsk?, at now: Date) -> Bool {
        guard let ask else { return false }
        let age = now.timeIntervalSince(ask.beat)
        return age >= 0 && age <= heardLately
    }

    /// A beat counts when it is recent and not from the future.
    public static func isFresh(_ beat: Date, at now: Date) -> Bool { abs(now.timeIntervalSince(beat)) <= stale }
}

/// What the Puma keyboard writes in its own file: its ask, whether it shows, its beat, and the last text it put in.
public struct KeyboardAsk: Codable, Sendable, Equatable {
    public let id: UUID
    public let act: DictationKey.Act
    public let isShowing: Bool
    public let beat: Date
    /// The id of the last text the keyboard put into the field.
    public let inserted: UUID?

    public init(id: UUID, act: DictationKey.Act, isShowing: Bool, beat: Date, inserted: UUID? = nil) {
        self.id = id
        self.act = act
        self.isShowing = isShowing
        self.beat = beat
        self.inserted = inserted
    }

    /// The keyboard shows and its beat is fresh.
    public func isHere(at now: Date) -> Bool { isShowing && Link.isFresh(beat, at: now) }
}

/// What the app says to the keyboard.
public enum AppAnswer: Codable, Sendable, Equatable {
    /// The microphone is on: a dictation can start from the keyboard, until then.
    case ready(until: ReadyEnd)
    /// Puma opens its microphone (`PhoneInput.opening`): the keyboard shows it is getting ready.
    case gettingReady
    /// `microphone`: the name of the input it hears with, empty where it has none to say.
    case listening(id: UUID, levels: [Double], words: String, microphone: String = "")
    /// Put in once, by the keyboard that asked.
    case text(id: UUID, String)
    case closed(Reason)

    public enum Reason: String, Codable, Sendable { case notOpen, noMicrophone, busy, lost, timedOut }
}

/// What the app writes in its own file: its answer and its beat.
public struct AppLine: Codable, Sendable, Equatable {
    public let answer: AppAnswer
    public let beat: Date

    public init(answer: AppAnswer, beat: Date) {
        self.answer = answer
        self.beat = beat
    }

    /// What the keyboard shows: the answer, or closed when the app stopped beating or its ready time is over.
    public func shown(at now: Date) -> AppAnswer {
        guard Link.isFresh(beat, at: now) else { return .closed(.notOpen) }
        if case .ready(let until) = answer, !until.isAfter(now) { return .closed(.timedOut) }
        return answer
    }
}
