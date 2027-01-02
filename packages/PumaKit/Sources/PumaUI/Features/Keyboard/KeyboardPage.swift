import PumaCore
import SwiftUI

/// The Puma keyboard: Puma's mark and the round mic over the keys the field asks for, or, while Puma listens, the
/// listening surface in their place, at the same height.
struct KeyboardPage: View {
    let keyboard: KeyboardModel
    let typing: TypingModel
    /// iOS draws no globe of its own under this keyboard, so it shows one: the host's to say.
    let needsGlobe: Bool

    var body: some View {
        let dictation = keyboard.dictation
        LetterKeyboard(isListening: dictation.isListening, mic: Self.mic(dictation), openPuma: keyboard.openPuma, dictate: keyboard.tapMic) {
            KeyboardLetters(typing: typing, needsGlobe: needsGlobe)
        } listening: {
            let heard = dictation.heard
            ListeningKeys(levels: heard.levels, words: heard.words, microphone: heard.microphone, isWriting: dictation.open?.act == .finish,
                          cancel: keyboard.cancel, finish: keyboard.finish)
        }
    }

    /// What the bar's mic says of the dictation: Puma getting ready, or why the last tap started nothing.
    static func mic(_ dictation: KeyboardDictation) -> KeyboardMic {
        switch dictation {
        case .gettingReady: .gettingReady
        case .failed(.closed(.busy)): .busy
        case .failed(.closed(.noMicrophone)): .noMicrophone
        case .idle, .listening, .writing, .inserted, .failed: .ready
        }
    }
}
