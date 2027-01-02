import Foundation
import Observation
import PumaCore

/// Records and listens, for a dictation as for a meeting. The one owner of whether something is being recorded.
@MainActor @Observable public final class Recorder {
    public enum Mode: Sendable { case idle, dictating, noting, finishing }
    /// What is recorded.
    public enum Kind: Sendable { case dictating, noting }

    /// What came out of a recording.
    public struct Recording: Sendable {
        public let heard: [Side: Heard]
        /// The words as they were heard live, should the accurate pass come back empty.
        public let live: [Side: [Word]]
        /// What heard the voices of each side of a meeting while it recorded.
        public let ears: [Side: any VoiceEar]

        /// The side with the most words tells the language and the length.
        public var main: Heard? { heard.values.max { $0.words.count < $1.words.count } }
    }

    private struct Track { let side: Side, source: any SoundSource, reader: any SpeechReader, ear: (any VoiceEar)? }

    /// Each state carries what only it has, so a recording without tracks, or tracks while idle, cannot be.
    private enum State {
        /// Until the models are loaded, or when they failed to.
        case loading
        case ready
        /// What it records, and what it listens with.
        case recording(Kind, [Track])
        /// Reading the last of it; the task hands the recording over.
        case finishing(Task<Void, Never>)
    }

    private var state = State.loading
    /// How loud the latest bits of sound were, 0 to 1, the newest last.
    public private(set) var levels = [Double](repeating: 0, count: 10)
    /// There was a voice a moment ago.
    public private(set) var hears = false
    public private(set) var live: [Side: [Word]] = [:]
    @ObservationIgnored public private(set) var startedAt = Date()

    @ObservationIgnored private var heardAt = Date.distantPast
    @ObservationIgnored private var callLevel: Float = 0
    /// The sides that gave anything but pure digital silence.
    @ObservationIgnored private var sounding: Set<Side> = []

    private let speech: any SpeechService
    private let sorter: any VoiceSorter
    private let sounds: any SoundSources
    private let access: any MacAccess
    private let preferences: Preferences
    private let toasts: Toasts

    public init(speech: any SpeechService, sorter: any VoiceSorter, sounds: any SoundSources, access: any MacAccess, preferences: Preferences,
                toasts: Toasts) {
        self.speech = speech
        self.sorter = sorter
        self.sounds = sounds
        self.access = access
        self.preferences = preferences
        self.toasts = toasts
    }

    public var mode: Mode {
        switch state {
        case .loading, .ready: .idle
        case .recording(.dictating, _): .dictating
        case .recording(.noting, _): .noting
        case .finishing: .finishing
        }
    }

    public var isReady: Bool { if case .loading = state { false } else { true } }

    private var tracks: [Track] { if case .recording(_, let tracks) = state { tracks } else { [] } }
    public var sides: [Side] { tracks.map(\.side) }
    public var elapsed: Double { Date().timeIntervalSince(startedAt) }

    public func load() async {
        do {
            try await speech.load(last: preferences.lastLanguage)
            if case .loading = state { state = .ready }
        } catch { toasts.show(.modelFailed { [weak self] in Task { await self?.load() } }) }
    }

    // MARK: Starting

    /// False: it did not start, and the person was told why. `onLost`: the microphone went away.
    public func start(_ kind: Kind, onLost: @escaping @MainActor () -> Void) -> Bool {
        guard isFree, mayListen else { return false }
        let began = Date()
        var trouble: Toast?, tracks: [Track] = []
        reset(began)
        for side in kind == .noting && preferences.hearsMac ? Side.allCases : [.room] {
            do { tracks.append(try open(side, kind, began, onLost)) } catch {
                // Without the microphone there is nothing to do; without the call the room is still worth writing down.
                trouble = side == .room ? .microphoneFailed : .callSoundFailed
                if side == .room { break }
            }
        }
        if let trouble { toasts.show(trouble) }
        guard !tracks.isEmpty else { return false }
        toasts.dismiss(titled: Toast.noMicrophoneTitle)
        state = .recording(kind, tracks)
        return true
    }

    private var isFree: Bool {
        switch mode {
        case .idle: if isReady { return true } else { toasts.show(.stillLoading) }
        // The pill shows it.
        case .noting, .dictating, .finishing: break
        }
        return false
    }

    private var mayListen: Bool {
        switch access.microphone {
        case .granted: return true
        case .notAsked:
            // The key is no longer held once the question is answered: the next press records.
            Task { toasts.show(await access.askForMicrophone() ? .microphoneOn : noMicrophone) }
        case .denied: toasts.show(noMicrophone)
        }
        return false
    }

    /// Settings opens only when the person presses Turn on.
    private var noMicrophone: Toast { .noMicrophone { [weak self] in self?.access.open(.microphone) } }

    private func reset(_ began: Date) {
        startedAt = began
        live = [:]
        levels = levels.map { _ in 0 }
        sounding = []
        callLevel = 0
        hears = false
        heardAt = .distantPast
    }

    private func open(_ side: Side, _ kind: Kind, _ began: Date, _ onLost: @escaping @MainActor () -> Void) throws -> Track {
        let source = try sounds.source(for: side, microphone: preferences.microphone)
        let listening = Listening(languages: preferences.languages, last: preferences.lastLanguage, began: began, purpose: kind == .noting ? .call : .dictation)
        // Who speaks matters in a meeting only.
        let ear = kind == .noting ? sorter.ear() : nil
        let reader = speech.reader(for: listening, ear: ear) { [weak self] words in if self?.startedAt == began { self?.live[side] = words } }
        try source.start(onSound: { [weak self] chunk, heardAt in
            reader.push(chunk, heardAt: heardAt)
            let level = Sound.loudness(chunk)
            Task { @MainActor in self?.hear(level, on: side) }
        }, onLost: onLost)
        return Track(side: side, source: source, reader: reader, ear: ear)
    }

    private func hear(_ level: Float, on side: Side) {
        guard case .recording = state else { return }
        if level > 0 { sounding.insert(side) }
        guard side == .room else {
            callLevel = level
            return
        }
        let loudest = max(level, callLevel)
        levels = levels.dropFirst() + [Double(min(1, loudest.squareRoot() * 2.4))]
        if loudest > Sound.voice { heardAt = Date() }
        let isHeard = Date().timeIntervalSince(heardAt) < 1.5
        if hears != isHeard { hears = isHeard }
    }

    /// The call is recorded but none of its sound has come in.
    public var isDeafToCall: Bool { sides.contains(.call) && !sounding.contains(.call) }

    // MARK: Ending

    /// Stops listening at once, and hands over the recording when all of it has been read.
    public func stop(then: @escaping @MainActor (Recording) -> Void) {
        guard case .recording(_, let tracks) = state else { return }
        tracks.forEach { $0.source.stop() }
        state = .finishing(Task {
            var heard: [Side: Heard] = [:]
            for track in tracks { heard[track.side] = await track.reader.finish() }
            state = .ready
            then(Recording(heard: heard, live: live, ears: tracks.reduce(into: [:]) { $0[$1.side] = $1.ear }))
        })
    }

    public func cancel() {
        guard case .recording(.dictating, let tracks) = state else { return }
        tracks.forEach { $0.source.stop() }
        state = .ready
    }

    /// Waits until the recording that was stopped has been handed over.
    public func finished() async { if case .finishing(let task) = state { await task.value } }
}
