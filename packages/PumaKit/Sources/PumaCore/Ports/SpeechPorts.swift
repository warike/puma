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
}

public struct MicrophoneChoice: Sendable, Hashable, Identifiable {
    public let id: String
    public let name: String

    public init(id: String, name: String) {
        self.id = id
        self.name = name
    }
}

/// What to listen for in one recording.
public struct Listening: Sendable {
    /// At least one.
    public let languages: [String]
    /// The language spoken last: it starts with that one.
    public let last: String
    public let began: Date

    public init(languages: [String], last: String, began: Date) {
        self.languages = languages
        self.last = last
        self.began = began
    }
}

/// Reads one recording: live words while sound arrives, then one accurate pass over all of it.
public protocol SpeechReader: Sendable {
    /// `heardAt`: when the first sample of `chunk` was heard.
    func push(_ chunk: [Float], heardAt: Date)
    func finish() async -> Heard
}

public protocol SpeechService: Sendable {
    /// Gets the models ready, the one of the language spoken last first.
    func load(last: String) async throws
    func reader(for listening: Listening, onWords: @escaping @MainActor ([Word]) -> Void) -> any SpeechReader
}

/// Tells voices apart in a finished recording.
public protocol VoiceSorter: Sendable {
    func stretches(in sound: [Int16]) async throws -> [VoiceStretch]
}

/// The other apps that use sound.
public protocol CallSensor: Sendable {
    /// The ones using it right now.
    func apps() -> [AppSound]
    /// The apps using sound each time that changes, the first time at once. Only the latest waits to be read.
    func changes() -> AsyncStream<[AppSound]>
}
