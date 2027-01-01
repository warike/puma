import Foundation

/// The phone's microphone input (ADR 0005), one state at a time. `PhoneSound` alone moves it; the app reads it, and
/// the keyboard's "getting ready" follows from `opening`.
public enum PhoneInput: Equatable, Sendable {
    /// Why the input did not open.
    public enum Trouble: Equatable, Sendable {
        /// The person has not allowed the microphone, or this is the simulator, whose microphone is the Mac's own.
        case notAllowed
        /// The sound system did not answer within `patience`.
        case noAnswer
        /// The sound system said no: a call holds the microphone, or there is none.
        case refused
    }

    case off, opening, on, failed(Trouble)

    /// How long the sound system may take to open the input before it counts as no answer.
    public static let patience: TimeInterval = 3

    /// Opening or open: a second open does nothing.
    public var isOpening: Bool { self == .opening || self == .on }
}
