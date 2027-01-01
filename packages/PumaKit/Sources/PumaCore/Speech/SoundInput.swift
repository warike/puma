/// A sound input as macOS lists it, before Puma decides whether a person can pick it.
public struct SoundInput: Sendable {
    public enum Kind: Sendable { case device, privateAggregate, gone }

    public let choice: MicrophoneChoice
    /// What Core Audio says of it: a device; an aggregate only this app sees, one macOS makes when the app opens the
    /// microphone; or no longer there.
    public let kind: Kind

    public init(_ choice: MicrophoneChoice, kind: Kind = .device) {
        self.choice = choice
        self.kind = kind
    }
}

extension MicrophoneChoice {
    /// The microphones a person can pick: those that are there and not made for this app's own sound. macOS names the
    /// aggregate it makes for an app by the app's process id, `app`, also when it cannot be told private.
    public static func pickable(_ inputs: [SoundInput], app: Int32) -> [MicrophoneChoice] {
        inputs.filter { $0.kind == .device && !$0.choice.id.hasPrefix("CADefaultDeviceAggregate-\(app)-") }.map(\.choice)
    }
}
