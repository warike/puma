import SwiftUI

/// The letter keyboard of iOS 26 with Puma's bar on top: the mark and the microphone over the letters, or, while Puma
/// listens, one calm pane in their place. It is as tall in both and stands on the same grey glass, with round top
/// corners and a thin line along them, so nothing moves between the two. Its keys and pane take their size from it.
public struct LetterKeyboard<Letters: View, Listening: View>: View {
    private let fit: KeyboardFit
    private let isListening: Bool
    private let openPuma: () -> Void
    private let dictate: () -> Void
    private let letters: Letters
    private let listening: Listening

    /// `letters`: a `LetterKeys`. `listening`: a `ListeningKeys`, shown in their place while `isListening`.
    public init(fit: KeyboardFit, isListening: Bool, openPuma: @escaping () -> Void, dictate: @escaping () -> Void,
                @ViewBuilder letters: () -> Letters, @ViewBuilder listening: () -> Listening) {
        self.fit = fit
        self.isListening = isListening
        self.openPuma = openPuma
        self.dictate = dictate
        self.letters = letters()
        self.listening = listening()
    }

    public var body: some View {
        let ground = UnevenRoundedRectangle(topLeadingRadius: Metrics.Keys.groundRadius, topTrailingRadius: Metrics.Keys.groundRadius)
        Group {
            if isListening {
                listening
            } else {
                VStack(spacing: 0) {
                    HStack {
                        RoundButton(.mark, "Open Puma", size: .keyWide, act: openPuma)
                        Spacer(minLength: 0)
                        RoundButton(.symbol("mic.fill"), "Dictate", tone: .main, size: fit.dot, act: dictate)
                    }
                    .padding(.horizontal, Space.s).frame(height: fit.bar).dynamicTypeSize(...KeyboardFit.largestBar)
                    letters
                }
                .padding(.horizontal, fit == .pad ? Space.s : Space.xxs)
            }
        }
        .frame(maxWidth: .infinity).frame(height: fit.height, alignment: .bottom)
        .surface(.glass(.keys), in: ground).overlay(ground.strokeBorder(Palette.Keys.rim, lineWidth: Metrics.hairline))
        .environment(\.keyboardFit, fit)
        .accessibilityElement(children: .contain).accessibilityIdentifier("Puma keyboard")
    }
}

/// While Puma listens: the round ✕ at the top left, the round ✓ where the microphone was, the bars in the middle, and
/// under them the words heard so far, or "Listening…", and the microphone it hears with.
public struct ListeningKeys: View {
    private let levels: [Double]
    private let words: String
    private let microphone: String
    private let cancel: () -> Void
    private let finish: () -> Void
    @Environment(\.keyboardFit) private var fit

    public init(levels: [Double], words: String, microphone: String, cancel: @escaping () -> Void, finish: @escaping () -> Void) {
        self.levels = levels
        self.words = words
        self.microphone = microphone
        self.cancel = cancel
        self.finish = finish
    }

    public var body: some View {
        VStack(spacing: Space.s) {
            HStack {
                RoundButton(.symbol("xmark"), "Cancel", size: fit.dot, act: cancel)
                Spacer(minLength: 0)
                RoundButton(.symbol("checkmark"), "Done", tone: .main, size: fit.dot, act: finish)
            }
            .frame(height: fit.bar).dynamicTypeSize(...KeyboardFit.largestBar)
            Spacer(minLength: 0)
            SoundBars(levels.suffix(Metrics.Keys.soundBars), look: .keys).frame(height: Metrics.Keys.quietBar + Metrics.Keys.loudBar)
            LiveWords(words, in: .keys)
            Text(microphone).textStyle(.small, .soft).lineLimit(1)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, Space.m).padding(.bottom, Space.s)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
