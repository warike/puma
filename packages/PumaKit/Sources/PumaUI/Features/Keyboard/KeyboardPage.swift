import PumaCore
import SwiftUI

/// The Puma keyboard: the round black mic when Puma is ready or closed, the words and the pill while it records, and
/// the keys that type without Puma. As tall in every state.
struct KeyboardPage: View {
    let keyboard: KeyboardModel
    /// iOS draws no globe of its own under this keyboard, so it shows one: the host's to say.
    let needsGlobe: Bool

    var body: some View {
        KeyboardGround {
            if keyboard.isRecording, case .listening(let levels, let words) = keyboard.state {
                PillStack {
                    WordsBubble(words)
                    RecordingPill(levels: levels, look: .dictating, since: keyboard.since ?? Date(), cancel: keyboard.cancel, end: keyboard.finish)
                }
            } else {
                RoundMic(act: keyboard.tapMic)
                if case .ready(let until) = keyboard.state { ReadyMark(until: until) }
            }
            TypingKeys {
                if needsGlobe { TypingKey("Next keyboard", symbol: "globe") { keyboard.press(.next) } }
                TypingKey("Space", symbol: "space", isWide: true) { keyboard.press(.space) }
                TypingKey("Delete", symbol: "delete.left") { keyboard.press(.delete) }
                TypingKey("Return", symbol: "return") { keyboard.press(.newLine) }
            }
        }
    }
}
