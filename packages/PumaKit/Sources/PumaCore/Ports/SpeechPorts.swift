import Foundation

/// Where sound comes from: the microphone, the Mac's own sound, or a file.
@MainActor public protocol SoundSource: AnyObject {
    /// `onSound` is called on the source's own thread, with when the first of its samples was heard: the time of the
    /// sound itself, not of its arrival, which a busy Mac can hold back. `onLost`: the sound ended by itself, as when a
    /// microphone goes away.
    func start(onSound: @escaping @Sendable ([Float], Date) -> Void, onLost: @escaping @MainActor () -> Void) throws
    func stop()
}

/// The sound sources of this Mac.
@MainActor public protocol SoundSources: AnyObject {
    /// `microphone`: the id of the chosen one; nil: whichever macOS uses.
    func source(for side: Side, microphone: String?) throws -> any SoundSource
    var microphones: [MicrophoneChoice] { get }
    /// The microphones each time one comes or goes, or macOS uses another; the first time at once. Only the latest waits to
    /// be read.
    func changes() -> AsyncStream<Microphones>
}

public struct MicrophoneChoice: Sendable, Hashable, Identifiable {
    /// How the person connected it. None: nobody did. It is the Mac's own, a phone nearby, or made up by an app.
    public enum Link: Sendable { case none, bluetooth, cable }

    public let id: String
    public let name: String
    public let link: Link

    public init(id: String, name: String, link: Link = .none) {
        self.id = id
        self.name = name
        self.link = link
    }
}

/// The microphones of this Mac at one moment.
public struct Microphones: Sendable, Equatable {
    public let all: [MicrophoneChoice]
    /// The id of the one macOS uses.
    public let used: String?

    public init(all: [MicrophoneChoice], used: String?) {
        self.all = all
        self.used = used
    }
}

/// What to listen for in one recording.
public struct Listening: Sendable {
    /// At least one.
    public let languages: [String]
    /// The language spoken last: it starts with that one.
    public let last: String
    public let began: Date
    /// How its end is read: only a dictation may end with its live words.
    public let purpose: Purpose

    public init(languages: [String], last: String, began: Date, purpose: Purpose) {
        self.languages = languages
        self.last = last
        self.began = began
        self.purpose = purpose
    }
}

/// Reads one recording: live words while sound arrives, and the accurate pass over all of it, which it reads as it
/// goes, some way behind the live words.
public protocol SpeechReader: Sendable {
    /// `heardAt`: when the first sample of `chunk` was heard.
    func push(_ chunk: [Float], heardAt: Date)
    func finish() async -> Heard
}

public protocol SpeechService: Sendable {
    /// Gets the models ready, the one of the language spoken last first.
    func load(last: String) async throws
    /// `ear`: hears the same sound as the reader keeps it, to tell the voices apart.
    func reader(for listening: Listening, ear: (any VoiceEar)?, onWords: @escaping @MainActor ([Word]) -> Void) -> any SpeechReader
}

/// Tells voices apart.
public protocol VoiceSorter: Sendable {
    /// In the whole of a sound file.
    func stretches(in sound: [Int16]) async throws -> [VoiceStretch]
    /// One that listens while it records, so that at the end only joining what it heard is left.
    func ear() -> any VoiceEar
    /// Who speaks when in what the ears heard, one after another: what they found is joined, and no sound is needed.
    func stretches(heard: [HeardVoices]) async throws -> [VoiceStretch]
}

/// Tells voices apart in one side of a recording while it records. It keeps what the models found, not the sound.
public protocol VoiceEar: Sendable {
    /// The next of the sound, in order, from the start of the recording.
    func hear(_ sound: [Int16])
}

/// What an ear heard, and where in the meeting it began to: after Resume, the second ear begins where the first part
/// ended.
public struct HeardVoices: Sendable {
    public let ear: any VoiceEar
    /// Seconds.
    public let at: Double

    public init(ear: any VoiceEar, at: Double) {
        self.ear = ear
        self.at = at
    }

    public func later(by seconds: Double) -> HeardVoices { HeardVoices(ear: ear, at: at + seconds) }
}

/// The other apps that use sound.
public protocol CallSensor: Sendable {
    /// The ones using it right now.
    func apps() -> [AppSound]
    /// The apps using sound each time that changes, the first time at once. Only the latest waits to be read.
    func changes() -> AsyncStream<[AppSound]>
}
