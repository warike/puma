import Foundation

/// The phone's microphone input (ADR 0005), one state at a time. `InputMachine` alone moves it; the app reads it, and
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
}

/// The moves of the phone's input, in one place: `PhoneSound` says what happened and does what comes back. The desk
/// that holds the engine takes one call at a time, in order, so every move out of `opening` closes the engine behind the
/// open that is still under way: an answer that comes late finds it closed again, and a newer open comes after it.
public struct InputMachine: Equatable, Sendable {
    public enum Event: Equatable, Sendable {
        /// Something asks for the input, and the microphone is allowed.
        case open
        /// A recording asks for the input, and the microphone is not allowed.
        case notAllowed
        /// The sound system opened the input for the open numbered `attempt`.
        case opened(attempt: Int)
        /// The open numbered `attempt` failed.
        case failed(attempt: Int, PhoneInput.Trouble)
        /// The ready time is over, and no recording runs.
        case end
        /// A call, Siri or an alarm took the microphone.
        case interrupted
        /// The engine's configuration changed, as a headset that comes or goes does, and it stopped itself.
        case changed(isListening: Bool)
        /// A recording starts on the input.
        case recordingStarts
        /// Puma asks the sound system for another session, as a recording starts or ends on an input that is open.
        case sessionChange
    }

    public enum Effect: Equatable, Sendable {
        /// Open the input for this attempt, and wait `PhoneInput.patience` for it.
        case open(attempt: Int)
        /// Stop the engine, after what the desk does now.
        case close
        /// Whoever listens loses the recording, so what was heard still goes in.
        case lose
        /// Ask the sound system for the session the input is held for now.
        case changeSession
    }

    public private(set) var input = PhoneInput.off
    /// Each open counts, so that the answer to an older one is known as late.
    public private(set) var attempt = 0

    /// A change of session was asked for on the open input: the engine stops itself at the new route, and the input
    /// opens again whether a recording listens or not, so Puma stays ready. Forgotten once the input is off or failed,
    /// and spent by the next change of the engine.
    public private(set) var awaitsNewRoute = false

    public init() {}

    /// The one place that moves `input`, and what a change of session asked for waits on.
    public mutating func take(_ event: Event) -> [Effect] {
        let effects = move(event)
        if case .changed = event { awaitsNewRoute = false }
        if ![.on, .opening].contains(input) { awaitsNewRoute = false }
        return effects
    }

    private mutating func move(_ event: Event) -> [Effect] {
        switch (event, input) {
        case (.open, .off), (.open, .failed): return open()
        case (.notAllowed, .off), (.notAllowed, .failed):
            input = .failed(.notAllowed)
            return []
        case (.opened(let number), .opening) where number == attempt:
            input = .on
            return []
        case (.failed(let number, let trouble), .opening) where number == attempt:
            input = .failed(trouble)
            return [.lose, .close]
        case (.end, .opening), (.end, .on), (.end, .failed):
            input = .off
            return [.close]
        case (.interrupted, .off): return [.lose]
        case (.interrupted, _):
            input = .off
            return [.lose, .close]
        case (.changed(let isListening), .on):
            input = .off
            return isListening || awaitsNewRoute ? [.close] + open() : [.close]
        case (.recordingStarts, .failed): return [.lose]
        case (.sessionChange, .on), (.sessionChange, .opening):
            awaitsNewRoute = true
            return [.changeSession]
        // Refused: a second open, a late or an older answer, the end of an input that is off, a change of an input
        // that is not on, a recording on an input that opens or is on, and a change of session asked with no input open.
        default: return []
        }
    }

    private mutating func open() -> [Effect] {
        attempt += 1
        input = .opening
        return [.open(attempt: attempt)]
    }
}
