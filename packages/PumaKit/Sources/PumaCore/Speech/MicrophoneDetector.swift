import Foundation

/// A microphone the person has just connected.
public struct NewMicrophone: Sendable, Equatable {
    public let choice: MicrophoneChoice
    /// The id of the one macOS used until then.
    public let before: String?

    public init(_ choice: MicrophoneChoice, before: String?) {
        self.choice = choice
        self.before = before
    }
}

/// Notices a microphone that was just connected, over Bluetooth or with a cable. Told the microphones each time they
/// change; those of the first time were there already.
public struct MicrophoneDetector: Sendable {
    public typealias Instant = ContinuousClock.Instant

    /// Headphones let go and come back when they change what they are used for, and when the Mac wakes. Only one that was
    /// away this long is new.
    static let awayForNew = Duration.seconds(60)

    /// The ids of the microphones there are; nil until the first look.
    private var present: Set<String>?
    /// When each one that is away was last there.
    private var left: [String: Instant] = [:]
    /// The one macOS uses, after the one it used before that.
    private var used: [String] = []

    public init() {}

    public mutating func look(at microphones: Microphones, at now: Instant) -> NewMicrophone? {
        let ids = Set(microphones.all.map(\.id)), known = present ?? ids, away = left
        for id in known.subtracting(ids) { left[id] = now }
        for id in ids { left[id] = nil }
        present = ids
        if let one = microphones.used, one != used.last { used = used.suffix(1) + [one] }
        let new = microphones.all.first { microphone in
            microphone.link != .none && !known.contains(microphone.id) && away[microphone.id].map { now - $0 >= Self.awayForNew } != false
        }
        return new.map { new in NewMicrophone(new, before: used.last { $0 != new.id }) }
    }
}
