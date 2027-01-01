import Foundation
import PumaCore

/// Every toast Puma shows, in one place: what it says, its tone, and whether it waits for the person. A title and at most
/// one short line; nothing the pill, a button or the page already shows.
extension Toast {
    typealias Act = @MainActor @Sendable () -> Void

    static var microphoneLost: Toast { Toast(.warning, "The microphone went away", line: "What was said is saved.") }
    static var noSpeech: Toast { Toast(.plain, "No speech heard", line: "Nothing was saved.") }
    static var microphoneFailed: Toast { Toast(.danger, "The microphone didn't start", line: "Nothing was recorded.") }
    static var callSoundFailed: Toast { Toast(.danger, "Puma can't hear the call", line: "The room is still written down.") }
    static var stillLoading: Toast { Toast(.plain, "Still getting ready", line: "Try again in a moment.") }
    static var microphoneOn: Toast { Toast(.success, "Microphone on", line: "Press the key again to talk.") }
    static var noDictation: Toast { Toast(.plain, "No dictation yet") }
    static var copied: Toast { Toast(.success, "Copied") }
    static var shortcutSaved: Toast { Toast(.success, "Shortcut saved") }
    /// The phone's keyboard was not there: the words of the typer say where the text went.
    static func copied(saying words: String) -> Toast { Toast(.success, words) }

    static func modelFailed(tryAgain: @escaping Act) -> Toast {
        Toast(.danger, "The speech model didn't load", line: "Nothing was recorded.", action: Action("Try again", act: tryAgain), isSticky: true)
    }

    static let noMicrophoneTitle = "Puma can't use the microphone"

    static func noMicrophone(turnOn: @escaping Act) -> Toast {
        Toast(.warning, noMicrophoneTitle, line: "Turn it on to dictate and take notes.", action: Action("Turn on", act: turnOn), isSticky: true)
    }

    static let deafToCallTitle = "Puma can't hear your Mac"

    static func deafToCall(turnOn: @escaping Act) -> Toast {
        Toast(.warning, deafToCallTitle, line: "Turn on your Mac's sound for calls.", action: Action("Turn on", act: turnOn), isSticky: true)
    }

    static let cantPasteTitle = "Puma can't paste yet"

    static func cantPaste(turnOn: @escaping Act) -> Toast {
        Toast(.warning, cantPasteTitle, line: "Your words are on the clipboard.", action: Action("Turn on", act: turnOn), isSticky: true)
    }
}
