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
        let dictation = keyboard.dictation, heard = dictation.heard
        LetterKeyboard(isListening: dictation.isListening, mic: dictation == .gettingReady ? .gettingReady : .ready,
                       openPuma: keyboard.openPuma, dictate: keyboard.tapMic) {
            LetterKeys(lines: typing.lines(showsGlobe: needsGlobe), plane: typing.typing.plane, returnWord: typing.typing.field.returnKey.word, act: typing.take)
        } listening: {
            ListeningKeys(levels: heard.levels, words: heard.words, microphone: heard.microphone, isWriting: dictation.open?.act == .finish,
                          cancel: keyboard.cancel, finish: keyboard.finish)
        }
    }
}
