import Foundation

/// Keeps notes on this Mac.
@MainActor public protocol NoteStore: AnyObject {
    var folder: URL { get }
    /// The newest first.
    func all() -> [Note]
    func save(_ note: Note)
    /// `toTrash`: the person deleted it, so they can still get it back. Otherwise it is only an empty draft.
    func delete(_ id: UUID, toTrash: Bool)
}

public protocol WritingService: Sendable {
    /// `onText` gets everything written so far, as it grows.
    func write(_ task: WritingTask, with writer: Writer, onText: @escaping @MainActor (String) -> Void) async throws -> String
    func isReady(_ writer: Writer) -> Bool
}

/// The calendars this Mac already has. What it says of a meeting goes where that meeting goes: see `Material`.
@MainActor public protocol CalendarSource: AnyObject {
    /// Starts reading when the person has allowed it; `onChange` gets the meetings of today and tomorrow.
    func start(onChange: @escaping @MainActor (CalendarReading) -> Void)
    /// Asks the person, or opens System Settings when they said no before.
    /// `onAnswer`: they answered the question, yes or no. macOS then brings the app used before to the front.
    /// It is not called when System Settings opens instead.
    func connect(onAnswer: @escaping @MainActor () -> Void)
    func refresh()
}

public struct CalendarReading: Sendable, Equatable {
    /// False: the Mac has no account to read meetings from.
    public let hasAccount: Bool
    public let events: [MeetingEvent]

    public init(hasAccount: Bool, events: [MeetingEvent]) {
        self.hasAccount = hasAccount
        self.events = events
    }
}

/// Puts text where the cursor is.
@MainActor public protocol TextTyper: AnyObject {
    /// False: it could not type, so the text is on the clipboard.
    func type(_ text: String) -> Bool
    /// Puts the text on the clipboard.
    func copy(_ text: String)
    /// What the person is told when the text went to the clipboard instead; nil: the Mac asks for the access to paste.
    var copiedWords: String? { get }
}

extension TextTyper {
    public var copiedWords: String? { nil }
}

public enum Permission: Sendable { case granted, denied, notAsked }

public enum SettingsPane: Sendable { case microphone, calendars, accounts, appleIntelligence, accessibility, systemAudio }

/// What the person allows, and the ways out of the app.
@MainActor public protocol MacAccess: AnyObject {
    var microphone: Permission { get }
    /// Puma may paste where the cursor is: Accessibility. Read without asking.
    var canPaste: Bool { get }
    func askForMicrophone() async -> Bool
    /// Asks for the microphone, the Mac's sound and typing right away, not in the middle of the first meeting.
    func askEarly(onTyping: @escaping @MainActor () -> Void)
    func open(_ pane: SettingsPane)
    func open(_ url: URL)
}

/// The keys that work in every app.
@MainActor public protocol ShortcutKeys: AnyObject {
    /// What can be live now: fn needs Accessibility, and another dictation app may own fn and Opt+M.
    var mac: ShortcutMap.Mac { get }
    /// Binds these keys, and hands what they do to `actions`. Returns the ones macOS would not give.
    @discardableResult func bind(_ keys: [ShortcutAction: [Shortcut]], to actions: ShortcutActions) -> Set<Shortcut>
    /// Cancel's keys belong to the app only while it is dictating.
    func catchEscape(_ action: (@MainActor () -> Void)?)
    /// Turns the keys off and hands over the next key pressed in Puma, once; nil: Escape, or Puma left the front. Then
    /// the keys come back.
    func listen(_ heard: @escaping @MainActor (Shortcut?) -> Void)
    /// Stops listening, and the keys come back.
    func stopListening()
}

/// What the keys are called now, such as "fn". They differ while another app owns them.
public struct ShortcutNames: Sendable, Equatable {
    public let dictate: String
    public let notetaker: String
    /// Another dictation app runs and has the usual keys.
    public let isShared: Bool

    public init(dictate: String = "fn", notetaker: String = "Opt+M", isShared: Bool = false) {
        self.isShared = isShared
        self.dictate = dictate
        self.notetaker = notetaker
    }

    /// The one line that says how to dictate, such as "Hold fn and speak".
    public var holdAndSpeak: String { "Hold \(dictate) and speak" }
}

@MainActor public struct ShortcutActions {
    public let down: @MainActor (ShortcutAction) -> Void
    public let up: @MainActor (ShortcutAction) -> Void
    /// fn turned out to be part of fn and another key, such as an arrow.
    public let chord: @MainActor () -> Void
    /// The keys were bound again without being asked: another dictation app came or went.
    public let changed: @MainActor () -> Void

    public init(down: @escaping @MainActor (ShortcutAction) -> Void, up: @escaping @MainActor (ShortcutAction) -> Void, chord: @escaping @MainActor () -> Void,
                changed: @escaping @MainActor () -> Void) {
        self.down = down
        self.up = up
        self.chord = chord
        self.changed = changed
    }

    public func dictateDown() { down(.pushToTalk) }
    public func dictateUp() { up(.pushToTalk) }
}

/// How near texts are in meaning across languages, on this Mac. Words find a meeting in the question's own language;
/// this finds the ones in another, which share no word with it.
public protocol MeaningService: Sendable {
    /// For each text in another language than the question, by its id, how near it is to it, from -1 to 1. Nothing for
    /// a text in the question's language, and nothing at all while the Mac has no model for it.
    func closeness(of question: String, to texts: [UUID: String]) async -> [UUID: Double]
}
