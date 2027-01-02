import Foundation

/// The first start on the iPhone and the iPad, one step at a time: the microphone, the Puma keyboard, its Full Access,
/// then a try. Every step but the last can be skipped. Where it begins is read from what the person already allowed;
/// `after(_:)` is the one place that says where each move leads.
public enum Onboarding: Equatable, Sendable {
    case microphone, keyboard, fullAccess, tryIt, finished

    public enum Move: Equatable, Sendable {
        /// The step's one wide button: allow the microphone, or open Settings.
        case next
        case skip
        /// The Puma keyboard talked to Puma lately: it is added, and it has Full Access.
        case keyboardHeard
        /// Done, on the last step.
        case finish
    }

    /// Where the first start begins: at the microphone until it is allowed; then at the keyboard, or at the try when
    /// the keyboard talked to Puma lately. An ask of the keyboard's from long ago proves nothing: Full Access may have been
    /// turned off since.
    public static func start(microphone: Permission, keyboardHeardLately: Bool) -> Onboarding {
        guard microphone == .granted else { return .microphone }
        return keyboardHeardLately ? .tryIt : .keyboard
    }

    /// Where `move` leads; nil when it is refused: the last step has no Skip, the keyboard is not heard before the
    /// microphone's step is passed, Done is only on the last step, and nothing moves once it is finished.
    public func after(_ move: Move) -> Onboarding? {
        switch (self, move) {
        case (.microphone, .next), (.microphone, .skip): .keyboard
        case (.keyboard, .next), (.keyboard, .skip): .fullAccess
        case (.keyboard, .keyboardHeard), (.fullAccess, .next), (.fullAccess, .skip), (.fullAccess, .keyboardHeard): .tryIt
        case (.tryIt, .finish): .finished
        default: nil
        }
    }

    /// The step, counted from 1, out of `steps`; nil once finished.
    public var page: Int? {
        switch self {
        case .microphone: 1
        case .keyboard: 2
        case .fullAccess: 3
        case .tryIt: 4
        case .finished: nil
        }
    }

    public static let steps = 4
}
