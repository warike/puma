import Foundation

/// How long Puma stays ready in the background, so the Puma keyboard can start a dictation from any app: the person's
/// choice in Settings, "Ready in the background". Only the Dictation page's round button and the keyboard's own link
/// make Puma ready; opening Puma does not.
public enum ReadyTime: String, CaseIterable, Sendable {
    /// Kept under the names they were first stored by.
    case oneDictation = "atOnce", fiveMinutes, fifteenMinutes, hour, untilStopped = "never"

    /// Its name in Settings.
    public var name: String {
        switch self {
        case .oneDictation: "For one dictation"
        case .fiveMinutes: "5 minutes"
        case .fifteenMinutes: "15 minutes"
        case .hour: "1 hour"
        case .untilStopped: "Until I stop it"
        }
    }

    /// How long Puma stays ready after a dictation ends; nil: until the person ends it, or iOS does.
    var afterDictation: TimeInterval? {
        switch self {
        case .oneDictation: 0
        case .fiveMinutes: 300
        case .fifteenMinutes: 900
        case .hour: 3_600
        case .untilStopped: nil
        }
    }

    /// Until when Puma is ready after a dictation that ended at `now`.
    public func untilAfterDictation(at now: Date) -> ReadyEnd { afterDictation.map { .at(now.addingTimeInterval($0)) } ?? .noEnd }

    /// Until when Puma is ready after the person made it ready at `now`: for the time chosen, or, when it ends at once,
    /// for the one dictation it waits for, at most `Link.ready`.
    public func untilAfterPress(at now: Date) -> ReadyEnd {
        guard let seconds = afterDictation else { return .noEnd }
        return .at(now.addingTimeInterval(seconds > 0 ? seconds : Link.ready))
    }
}

/// Where a ready time ends: at a time, or nowhere, when Puma stays ready until the person ends it or iOS does. A later
/// end is the greater, and no end the greatest.
public enum ReadyEnd: Codable, Hashable, Comparable, Sendable {
    case at(Date)
    case noEnd

    /// Puma is still ready at `now`.
    public func isAfter(_ now: Date) -> Bool {
        switch self {
        case .at(let end): end > now
        case .noEnd: true
        }
    }
}

/// How the phone's audio session holds the microphone: what it is for, and the options it asks for. `PhoneSound` asks
/// for one, and the sound adapter turns it into the system's own.
public struct InputSession: Equatable, Sendable {
    public enum Category: Equatable, Sendable {
        /// The microphone, and sound out.
        case recordsAndPlays
        /// Sound out only: the silence that keeps the app awake while a file stands in for the microphone.
        case playsOnly
    }

    public enum Option: Hashable, Sendable {
        case mixesWithOthers, speakerByDefault
        /// A headset's microphone over the Bluetooth link for calls, which turns every headset's sound to call quality.
        case headsetMicrophone
        /// A headset's sound in full quality, out only: its microphone is not used.
        case headsetSound
    }

    /// What the session holds, and for what.
    public enum Use: Equatable, Sendable {
        /// Puma is only ready: no recording yet.
        case ready
        /// A recording; `builtIn`: the person keeps to the phone's own microphone, even with a headset in.
        case recording(builtIn: Bool)
        /// A file stands in for the microphone.
        case file
    }

    public let category: Category
    public let options: Set<Option>
    /// The phone's own microphone is asked for by name, whatever headset is in.
    public let prefersBuiltInMicrophone: Bool

    /// While Puma is only ready it holds the phone's own microphone without the call link, so a headset keeps its full
    /// sound; a recording takes the headset's microphone only when the person chose so.
    public init(for use: Use) {
        switch use {
        case .ready, .recording(builtIn: true):
            category = .recordsAndPlays
            options = [.mixesWithOthers, .speakerByDefault, .headsetSound]
            prefersBuiltInMicrophone = true
        case .recording(builtIn: false):
            category = .recordsAndPlays
            options = [.mixesWithOthers, .speakerByDefault, .headsetMicrophone]
            prefersBuiltInMicrophone = false
        case .file:
            category = .playsOnly
            options = [.mixesWithOthers]
            prefersBuiltInMicrophone = false
        }
    }
}
