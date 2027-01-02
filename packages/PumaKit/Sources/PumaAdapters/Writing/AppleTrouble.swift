import Foundation
import FoundationModels
import PumaCore

/// What goes wrong in Apple's model, in Puma's words, with what to do next. Apple's own text is never shown. What differs
/// between the Mac and the phone comes from `PlatformWords`.
enum AppleTrouble {
    private static let settings = PlatformWords.appleSettings, otherwise = PlatformWords.otherWriter

    static let off = said("Apple Intelligence is off. Turn it on in \(settings), then try again.")
    static let noDevice = said("Apple Intelligence does not run on \(PlatformWords.here).\(otherwise)")
    static let notReady = said("Apple's model is still getting ready. Wait until \(settings) says it is ready, then try again.")
    static let tooLong = said("Your own notes on this meeting are too long for Apple's model. Shorten them, then try again.\(otherwise)")
    static let unreadable = said("Apple's model could not read this meeting, even in small parts. Try again.\(otherwise)")
    static let language = said("Apple's model does not write in the language of this meeting yet. The transcript is kept.\(otherwise)")
    static let refused = said("Apple's model would not write about this meeting. The transcript is kept.\(otherwise)")
    static let busy = said("Apple's model is busy. Try again in a minute.")
    static let stopped = said("Apple's model stopped before it finished. Try again.")

    /// Why the model cannot be asked at all; nil when it can.
    static func unavailable(_ availability: SystemLanguageModel.Availability) -> WritingError? {
        switch availability {
        case .available: nil
        case .unavailable(.modelNotReady): notReady
        case .unavailable(.deviceNotEligible): noDevice
        default: off
        }
    }

    /// Every error of the model, as one of the sentences above. A stop asked for stays a stop.
    static func sentence(for error: Error) -> Error {
        if error is CancellationError || error is WritingError { return error }
        guard let error = error as? LanguageModelSession.GenerationError else { return stopped }
        return switch error {
        case .exceededContextWindowSize: unreadable
        case .assetsUnavailable: notReady
        case .guardrailViolation, .refusal: refused
        case .unsupportedLanguageOrLocale: language
        case .rateLimited, .concurrentRequests: busy
        default: stopped
        }
    }

    private static func said(_ sentence: String) -> WritingError { WritingError(errorDescription: sentence) }
}
