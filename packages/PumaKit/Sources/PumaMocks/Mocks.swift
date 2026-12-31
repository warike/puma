import Foundation
import PumaCore

/// Reads nothing: hands out the words it is given.
public struct ScriptedSpeech: SpeechService {
    private let heard: Heard

    public init(_ text: String, seconds: Double = 5, language: String = "en", otherLanguage: String? = nil) {
        let words = text.split(separator: " ").enumerated().map { Word(String($1), start: Double($0) * 0.3, end: Double($0) * 0.3 + 0.25) }
        heard = Heard(words: words, sound: [Int16](repeating: 0, count: Sound.count(seconds)), language: language, otherLanguage: otherLanguage)
    }

    public func load(last: String) async throws {}

    public func reader(for listening: Listening, onWords: @escaping @MainActor ([Word]) -> Void) -> any SpeechReader { Reader(heard: heard, onWords: onWords) }

    private struct Reader: SpeechReader {
        let heard: Heard
        let onWords: @MainActor ([Word]) -> Void
        func push(_ chunk: [Float], heardAt: Date) { DispatchQueue.main.async { onWords(heard.words) } }
        func finish() async -> Heard { heard }
    }
}

/// Sound that a test plays by hand.
public final class HandSounds: SoundSources {
    public final class Source: SoundSource {
        private var onSound: (@Sendable ([Float], Date) -> Void)?
        private var onLost: (@MainActor () -> Void)?
        public private(set) var isOn = false

        public func start(onSound: @escaping @Sendable ([Float], Date) -> Void, onLost: @escaping @MainActor () -> Void) {
            self.onSound = onSound
            self.onLost = onLost
            isOn = true
        }

        public func stop() { isOn = false }
        public func play(_ level: Float = 0.3) { onSound?([Float](repeating: level, count: Sound.rate / 10), Date()) }
        public func lose() { onLost?() }
    }

    public private(set) var sources: [Side: Source] = [:]
    public let microphones = [MicrophoneChoice(id: "desk", name: "Desk microphone")]
    public init() {}

    public func source(for side: Side, microphone: String?) -> any SoundSource {
        let source = Source()
        sources[side] = source
        return source
    }
}

/// Plays sound at the speed of real sound, a tenth of a second at a time, then silence. Off the main actor, like a
/// microphone: work on the main actor must not hold the sound back, or the reader takes the delay for a gap and puts
/// silence into the speech.
public final class PlayedSound: SoundSource {
    private let count: Int
    private let speed: Double
    private let piece: @Sendable (Range<Int>) -> [Float]
    private var player: Task<Void, Never>?

    public convenience init(_ sound: [Float]) { self.init(count: sound.count) { Array(sound[$0]) } }

    /// `count` samples, read a `piece` at a time, `speed` times as fast as real sound. Each piece is heard by the clock
    /// of the sound, right after the one before, however fast it plays.
    public init(count: Int, speed: Double = 1, piece: @escaping @Sendable (Range<Int>) -> [Float]) {
        (self.count, self.speed, self.piece) = (count, speed, piece)
    }

    public func start(onSound: @escaping @Sendable ([Float], Date) -> Void, onLost: @escaping @MainActor () -> Void) {
        let step = Sound.rate / 10, heard = Date()
        player = Task.detached { [count, speed, piece] in
            let clock = ContinuousClock(), began = clock.now
            for part in 0... {
                try? await clock.sleep(until: began + .milliseconds(100 * (part + 1)) / speed)
                if Task.isCancelled { return }
                let start = min(part * step, count), sound = piece(start..<min(start + step, count))
                onSound(sound + [Float](repeating: 0, count: step - sound.count), heard + Sound.seconds(part * step))
            }
        }
    }

    public func stop() { player?.cancel() }
}

public struct ScriptedVoices: VoiceSorter {
    private let stretches: [VoiceStretch]
    public init(_ stretches: [VoiceStretch] = []) { self.stretches = stretches }
    public func stretches(in sound: [Int16]) async throws -> [VoiceStretch] { stretches }
}

/// Writes the same text whatever it is asked, bit by bit, and keeps what each writer was asked. `lock` guards what it keeps
/// and how it writes.
public final class ScriptedWriting: WritingService, @unchecked Sendable {
    private let summary: String
    private let answer: String
    private var pause: Duration
    private let ready: Set<Writer>
    /// Guards `asked`: tasks write from any thread.
    private let lock = NSLock()
    private var asked: [(Writer, WritingTask)] = []
    private var why: String?

    public init(summary: String = "# Pricing\nThe page is ready.", answer: String = "You promised Anna the pricing page.", pause: Duration = .zero,
                ready: Set<Writer> = [.mac]) {
        self.summary = summary
        self.answer = answer
        self.pause = pause
        self.ready = ready
    }

    /// Who was asked to write, and what, in order.
    public var tasks: [(writer: Writer, task: WritingTask)] { lock.withLock { asked.map { (writer: $0.0, task: $0.1) } } }

    /// From now on each writer takes this long between the parts it writes.
    public func pause(_ pause: Duration) { lock.withLock { self.pause = pause } }

    /// From now on each writer fails, and says this; nil: it writes again.
    public func fail(saying why: String?) { lock.withLock { self.why = why } }

    public func write(_ task: WritingTask, with writer: Writer, onText: @escaping @MainActor (String) -> Void) async throws -> String {
        let (why, pause) = lock.withLock {
            asked.append((writer, task))
            return (self.why, self.pause)
        }
        if let why { throw ScriptedTrouble(errorDescription: why) }
        guard task.instructions.hasPrefix("You write the notes") else { return answer }
        for part in [0.3, 0.7] {
            await onText(String(summary.prefix(Int(Double(summary.count) * part))))
            try await Task.sleep(for: pause)
        }
        return summary
    }

    public func isReady(_ writer: Writer) -> Bool { ready.contains(writer) }
}

struct ScriptedTrouble: LocalizedError { let errorDescription: String? }

/// A command line that says what it is told to: a login, then the steps of a sign-in.
public final class ScriptedSignIn: SignInTool {
    public var logins: [Provider: Login]
    /// What each sign-in says, one after the other.
    public var script: [Provider: [SignInEvent]]
    /// Said once a code comes.
    public var answer: SignInEvent = .accepted(Account(isOwnLogin: false))
    public private(set) var codes: [String] = []
    public private(set) var started: [Provider] = []
    public private(set) var cancelled: [Provider] = []
    private var listeners: [Provider: @MainActor (SignInEvent) -> Void] = [:]

    public init(logins: [Provider: Login] = [:], script: [Provider: [SignInEvent]] = [:]) {
        self.logins = logins
        self.script = script
    }

    /// How long a look at the login takes: what it says is what was there when it was asked.
    public var lookTakes: Duration = .zero

    public func status(of provider: Provider) async -> Login {
        let login = logins[provider] ?? .signedOut
        if lookTakes > .zero { try? await Task.sleep(for: lookTakes) }
        return login
    }

    public func start(_ provider: Provider, onEvent: @escaping @MainActor (SignInEvent) -> Void) {
        started.append(provider)
        listeners[provider] = onEvent
        script[provider, default: []].forEach(onEvent)
    }

    public func send(code: String, to provider: Provider) {
        codes.append(code)
        listeners[provider]?(answer)
    }

    /// A late word of a cancelled sign-in still reaches its listener, as it can from a real one.
    public func cancel(_ provider: Provider) { cancelled.append(provider) }

    /// The command line says something more.
    public func say(_ event: SignInEvent, for provider: Provider) { listeners[provider]?(event) }
}

/// Notes that are gone when the test is.
public final class MemoryNotes: NoteStore {
    public let folder = URL(fileURLWithPath: "/tmp/puma-notes")
    public private(set) var notes: [UUID: Note]
    public private(set) var trash: [UUID] = []

    public init(_ notes: [Note] = []) { self.notes = Dictionary(uniqueKeysWithValues: notes.map { ($0.id, $0) }) }

    public func all() -> [Note] { notes.values.sorted { $0.date > $1.date } }
    public func save(_ note: Note) { notes[note.id] = note }

    public func delete(_ id: UUID, toTrash: Bool) {
        if notes.removeValue(forKey: id) != nil, toTrash { trash.append(id) }
    }
}

public final class ScriptedCalendar: CalendarSource {
    private var onChange: (@MainActor (CalendarReading) -> Void)?
    private var reading: CalendarReading?
    /// What the person answers to the question.
    public var allows = true

    /// Nil: the person has not connected a calendar.
    public init(_ reading: CalendarReading? = nil) { self.reading = reading }

    public func start(onChange: @escaping @MainActor (CalendarReading) -> Void) {
        self.onChange = onChange
        refresh()
    }

    public func connect(onAnswer: @escaping @MainActor () -> Void) {
        if allows { show([]) }
        onAnswer()
    }
    public func refresh() { if let reading { onChange?(reading) } }

    public func show(_ events: [MeetingEvent], hasAccount: Bool = true) {
        reading = CalendarReading(hasAccount: hasAccount, events: events)
        refresh()
    }
}

/// The apps a test says are using sound.
public struct ScriptedCalls: CallSensor {
    private let sounds: [AppSound]
    public init(_ sounds: [AppSound] = []) { self.sounds = sounds }
    public func apps() -> [AppSound] { sounds }

    public func changes() -> AsyncStream<[AppSound]> {
        AsyncStream(bufferingPolicy: .bufferingNewest(1)) { $0.yield(sounds) }
    }
}

public final class PaperTyper: TextTyper {
    public private(set) var typed: [String] = []
    private let canType: Bool
    public init(canType: Bool = true) { self.canType = canType }

    public func type(_ text: String) -> Bool {
        typed.append(text)
        return canType
    }
}

public final class HandKeys: ShortcutKeys {
    public let names = ShortcutNames()
    public private(set) var actions: ShortcutActions?
    public private(set) var escape: (@MainActor () -> Void)?
    public init() {}
    public func bind(_ actions: ShortcutActions) { self.actions = actions }
    public func catchEscape(_ action: (@MainActor () -> Void)?) { escape = action }
}

/// Allows what the test says, and remembers what was opened.
public final class OpenAccess: MacAccess {
    public private(set) var panes: [SettingsPane] = []
    public private(set) var links: [URL] = []
    public let microphone: Permission
    public init(microphone: Permission = .granted) { self.microphone = microphone }
    public func askForMicrophone() async -> Bool { true }
    public func askEarly(onTyping: @escaping @MainActor () -> Void) {}
    public func open(_ pane: SettingsPane) { panes.append(pane) }
    public func open(_ url: URL) { links.append(url) }
}

/// Says how near each text is as it is told, whatever the question.
public struct ScriptedMeaning: MeaningService {
    private let closeness: [UUID: Double]
    public init(_ closeness: [UUID: Double] = [:]) { self.closeness = closeness }
    public func closeness(of question: String, to texts: [UUID: String]) async -> [UUID: Double] { closeness.filter { texts[$0.key] != nil } }
}
