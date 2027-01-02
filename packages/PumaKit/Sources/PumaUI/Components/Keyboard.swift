import SwiftUI

/// What the bar's microphone shows: ready to tap; Puma opening its microphone, which a tap cannot hurry; or why the
/// last tap started nothing, beside a mic that opens Puma.
public enum KeyboardMic: Sendable, Equatable {
    case ready, gettingReady, busy, noMicrophone

    /// The line beside the mic, and what VoiceOver says of it.
    var note: (text: LocalizedStringKey, spoken: String)? {
        switch self {
        case .ready: nil
        case .gettingReady: ("Getting ready…", "Getting ready")
        case .busy: ("Puma is taking notes", "Puma is taking notes")
        case .noMicrophone: ("No microphone", "No microphone")
        }
    }
}

/// The letter keyboard of iOS 26 with Puma's bar on top: the mark and the microphone over the letters, or, while Puma
/// listens, one calm pane in their place. It is as tall in both and stands on the same grey glass, with round top
/// corners and a thin line along them, so nothing moves between the two. Its keys and pane take their size from it.
public struct LetterKeyboard<Letters: View, Listening: View>: View {
    private let given: KeyboardFit?
    private let isListening: Bool
    private let mic: KeyboardMic
    private let openPuma: () -> Void
    private let dictate: () -> Void
    /// Built only for the side that shows: no letters while Puma listens, no pane while the letters show.
    private let letters: () -> Letters
    private let listening: () -> Listening

    #if !os(macOS)
    @Environment(\.horizontalSizeClass) private var horizontal
    @Environment(\.verticalSizeClass) private var vertical
    #endif

    /// `letters`: a `LetterKeys`. `listening`: a `ListeningKeys`, shown in their place while `isListening`, in one motion
    /// that only fades with Reduce Motion. `fit`: nil takes it from the size classes it is shown in.
    public init(fit: KeyboardFit? = nil, isListening: Bool, mic: KeyboardMic = .ready, openPuma: @escaping () -> Void, dictate: @escaping () -> Void,
                @ViewBuilder letters: @escaping () -> Letters, @ViewBuilder listening: @escaping () -> Listening) {
        given = fit
        self.isListening = isListening
        self.mic = mic
        self.openPuma = openPuma
        self.dictate = dictate
        self.letters = letters
        self.listening = listening
    }

    private var fit: KeyboardFit {
        #if os(macOS)
        given ?? .phone
        #else
        given ?? KeyboardFit(horizontal: horizontal, vertical: vertical)
        #endif
    }

    public var body: some View {
        let ground = UnevenRoundedRectangle(topLeadingRadius: Metrics.Keys.groundRadius, topTrailingRadius: Metrics.Keys.groundRadius), fit = fit
        ZStack(alignment: .top) {
            if isListening {
                listening().arrives(.veil)
            } else {
                VStack(spacing: 0) {
                    HStack {
                        RoundButton(.mark, "Open Puma", size: .keyWide, act: openPuma)
                        Spacer(minLength: 0)
                        if let note = mic.note { Text(note.text).textStyle(.small, .soft).lineLimit(1).accessibilityHidden(true) }
                        RoundButton(.symbol("mic.fill"), "Dictate", tone: .main, size: fit.dot, act: dictate)
                            .disabled(mic == .gettingReady).accessibilityValue(mic.note?.spoken ?? "")
                    }
                    .padding(.horizontal, Space.s).frame(height: fit.bar).dynamicTypeSize(...KeyboardFit.largestBar)
                    letters()
                }
                .padding(.horizontal, fit == .pad ? Space.s : Space.xxs).arrives(.fade)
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
    private let step: Step
    private let cancel: () -> Void
    private let finish: () -> Void
    @Environment(\.keyboardFit) private var fit

    /// Where the dictation stands, for the two buttons: Puma has not said it listens yet, so ✕ goes but ✓ has nothing
    /// to finish; it listens, and both go; or ✓ was tapped and Puma writes the words down, so neither does more.
    public enum Step: Sendable, Equatable {
        case waiting, listening, writing

        var canCancel: Bool { self != .writing }
        var canFinish: Bool { self == .listening }
    }

    public init(levels: [Double], words: String, microphone: String, step: Step = .listening, cancel: @escaping () -> Void, finish: @escaping () -> Void) {
        self.levels = levels
        self.words = words
        self.microphone = microphone
        self.step = step
        self.cancel = cancel
        self.finish = finish
    }

    public var body: some View {
        VStack(spacing: Space.s) {
            HStack {
                RoundButton(.symbol("xmark"), "Cancel", size: fit.dot, act: cancel).disabled(!step.canCancel)
                Spacer(minLength: 0)
                RoundButton(.symbol("checkmark"), "Finish and paste", tone: .main, size: fit.dot, act: finish).disabled(!step.canFinish)
            }
            .frame(height: fit.bar).dynamicTypeSize(...KeyboardFit.largestBar)
            Spacer(minLength: 0)
            SoundBars(levels.suffix(Metrics.Keys.soundBars), look: .keys).frame(height: Metrics.Keys.quietBar + Metrics.Keys.loudBar)
            LiveWords(words, in: .keys)
            if !microphone.isEmpty { Text(verbatim: microphone).textStyle(.small, .soft).lineLimit(1) }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, Space.m).padding(.bottom, Space.s)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
