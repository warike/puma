import Foundation
import Observation
import PumaCore

/// What floats over every app: the pill at the side, or the black around the camera. It holds the cards and the pointer; the rest it reads from the models
/// that own it.
@MainActor @Observable public final class IslandModel {
    /// What stands beside the camera.
    public enum Wings: Equatable, Sendable { case none, rest, dictating, working, noting }

    /// What stands under it.
    public enum Panel: Equatable, Sendable {
        case none, choices, talk
        /// The key that finishes a dictation.
        case hint(key: String)
        case words(String)
        case notice(String)
        case card(Card)
    }

    public enum Card: Equatable, Sendable {
        case call(CallOffer)
        case stopped
        case question(Question)
        /// Use this one?
        case microphone(NewMicrophone)
    }

    /// Another app is in a call, or a meeting is about to start.
    public struct CallOffer: Equatable, Sendable {
        public let title: String
        public let when: String
        /// Where to join; the button then does both.
        public let link: URL?

        public init(title: String, when: String, link: URL? = nil) {
            self.title = title
            self.when = when
            self.link = link
        }
    }

    public enum Question: Equatable, Sendable {
        /// Only a few words were captured. Keep this note?
        case keep(UUID)
        /// It sounded like this language, which is not one of the chosen.
        case add(language: String)
        /// Puma may not paste: the text is on the clipboard. Turn pasting on?
        case paste
    }

    public static let secondsToResume = 7.0
    /// Enough to cross a gap, too short to notice.
    private static let secondsToLeave = 0.05
    /// How many icons the open row has.
    nonisolated static let choices = 4
    private static let longestWords = 130

    /// Moves the pill by what the pointer moved. The shell knows how.
    @ObservationIgnored var onDrag: (_ by: CGSize, _ isDropped: Bool) -> Void = { _, _ in }
    public private(set) var isPointed = false
    /// The icon of the open row that the pointer is on, or was on last.
    public private(set) var pointed = 0
    public private(set) var card: Card?
    /// How long an offer waits.
    @ObservationIgnored var secondsToAnswer = 15.0
    @ObservationIgnored private var leaving: Task<Void, Never>?
    @ObservationIgnored private var expiring: Task<Void, Never>?

    private let recorder: Recorder
    private let meeting: MeetingModel
    private let notices: Notices
    private let windows: WindowsModel
    private let preferences: Preferences
    private let keyboard: ShortcutsModel

    init(recorder: Recorder, meeting: MeetingModel, notices: Notices, windows: WindowsModel, preferences: Preferences, keyboard: ShortcutsModel) {
        self.recorder = recorder
        self.meeting = meeting
        self.notices = notices
        self.windows = windows
        self.preferences = preferences
        self.keyboard = keyboard
    }

    public var wings: Wings {
        if card != nil, notices.text == nil { return .none }
        switch recorder.mode {
        case .idle: return isPointed || notices.text != nil ? .none : .rest
        case .dictating: return .dictating
        case .noting: return .noting
        case .finishing: return .working
        }
    }

    public var panel: Panel {
        if let text = notices.text { return .notice(text) }
        if let card { return .card(card) }
        switch recorder.mode {
        case .idle: return isPointed ? .choices : .none
        // The moving bars already say it listens: words only once there are some.
        case .dictating where preferences.liveText && !words.isEmpty: return .words(words)
        case .dictating: return isPointed ? .hint(key: keyboard.names.dictate) : .none
        case .noting: return isPointed && !windows.isShown(.meeting) && isSaid ? .talk : .none
        case .finishing: return .none
        }
    }

    /// The panel shows only what is said, so only that counts: as many words as a writer needs to read.
    private var isSaid: Bool { Note.hasSomethingToRead(said: meeting.turns, thoughts: nil) }

    private var words: String {
        let text = Word.join(recorder.live[.room] ?? []).replacingOccurrences(of: "\n", with: " ")
        return text.count > Self.longestWords ? "…" + text.suffix(Self.longestWords) : text
    }

    // MARK: The pointer

    public func point(at choice: Int) { if choice != pointed { pointed = choice } }

    /// Leaves a moment to come back, and time to read a card while the pointer is on it.
    public func point(isInside: Bool) {
        leaving?.cancel()
        guard isInside != isPointed else { return }
        guard !isInside else {
            isPointed = true
            expiring?.cancel()
            return
        }
        leaving = later(.seconds(Self.secondsToLeave)) { [weak self] in
            self?.isPointed = false
            self?.expire()
        }
    }

    // MARK: Cards

    public func show(_ card: Card) {
        notices.clear()
        self.card = card
        expire()
    }

    public func closeCard() {
        expiring?.cancel()
        card = nil
    }

    /// A question waits; an offer goes away by itself.
    private func expire() {
        expiring?.cancel()
        let seconds: Double? = switch card {
        case .call: secondsToAnswer
        // It may come up under the pointer, and then waits until the pointer leaves.
        case .microphone: isPointed ? nil : secondsToAnswer
        case .stopped: Self.secondsToResume
        case .question, nil: nil
        }
        guard let seconds else { return }
        expiring = later(.seconds(seconds)) { [weak self] in self?.card = nil }
    }
}

extension IslandModel.Question {
    /// What the card asks, in words: its title, a line about it, and its two answers.
    /// `tip`: what yes does, where its name does not say it all.
    public var words: (title: String, about: String, no: String, yes: String, tip: String?) {
        switch self {
        case .keep: ("Started by mistake?", "Only a few words were captured.", "Discard", "Keep", nil)
        case .paste: ("Puma can't paste yet", "Your words are on the clipboard.", "Not now", "Turn on", "Opens Accessibility in System Settings")
        case .add(let code):
            ("Speaking \(Language.name(of: code))?", "Add it, so it is always written down right.", "Not now", "Add \(Language.name(of: code))", nil)
        }
    }
}
