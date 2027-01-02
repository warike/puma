import SwiftUI

/// The letter that shows over a key while the finger is on it, on an iPhone, as the system's keyboard shows it: larger,
/// on the key's own fill, standing on the key.
struct KeyBalloon: View {
    private let text: String
    private let key: CGRect

    init(_ text: String, over key: CGRect) {
        self.text = text
        self.key = key
    }

    var body: some View {
        Text(verbatim: text).font(Typeface.keyBalloon).foregroundStyle(Palette.ink)
            .frame(width: key.width, height: key.height + Metrics.Keys.balloonLift)
            .background(Palette.Keys.letter, in: .rect(cornerRadius: Metrics.Keys.letterRadius))
            .castShadow(.card)
            .offset(x: key.minX, y: key.minY - Metrics.Keys.balloonLift - key.height / 2)
            .allowsHitTesting(false).accessibilityHidden(true)
    }
}

/// The accents of a held letter, over it in a row; the one under the finger in the strong fill. Lifting types it.
struct AccentBalloon: View {
    private let accents: [KeyAccent]
    private let chosen: Int
    private let frame: CGRect

    init(_ accents: [String], chosen: Int, over frame: CGRect) {
        self.accents = KeyAccent.all(accents)
        self.chosen = chosen
        self.frame = frame
    }

    var body: some View {
        HStack(spacing: 0) {
            ForEach(accents) { accent in
                Text(verbatim: accent.text).font(Typeface.keyBalloon).foregroundStyle(accent.id == chosen ? Palette.onStrong : Palette.ink)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(accent.id == chosen ? Palette.strong : .clear, in: .rect(cornerRadius: Metrics.Keys.letterRadius))
            }
        }
        .padding(Space.xxs).frame(width: frame.width, height: frame.height)
        .background(Palette.Keys.letter, in: .rect(cornerRadius: Metrics.Keys.letterRadius)).castShadow(.card)
        .offset(x: frame.minX, y: frame.minY - frame.height - Metrics.Keys.balloonLift / 2)
        .allowsHitTesting(false).accessibilityHidden(true)
    }
}

/// One accent of a held letter, by its place among them.
struct KeyAccent: Identifiable, Equatable {
    let id: Int
    let text: String

    static func all(_ accents: [String]) -> [KeyAccent] { accents.enumerated().map { KeyAccent(id: $0, text: $1) } }
}
