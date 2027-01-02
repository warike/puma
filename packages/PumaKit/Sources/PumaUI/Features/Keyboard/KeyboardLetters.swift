import PumaCore
import SwiftUI

/// The keys alone, which follow the finger on them, the plane and the field: a key press redraws them, not the bar.
struct KeyboardLetters: View {
    let typing: TypingModel
    let needsGlobe: Bool

    var body: some View {
        LetterKeys(lines: typing.lines(showsGlobe: needsGlobe), plane: typing.plane, returnWord: typing.field.returnKey.word,
                   touch: typing.touch, send: typing.send, act: typing.take)
    }
}
