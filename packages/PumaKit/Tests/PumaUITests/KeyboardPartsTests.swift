import PumaCore
@testable import PumaUI
import SwiftUI
import Testing
#if os(macOS)
import AppKit
#else
import UIKit
#endif

/// The parts the Puma keyboard is built from: keys that line up with the system's, a keyboard as tall idle as while it
/// listens, on one grey glass, bars in the page's ink, and live words that keep the newest and never end in "…".
@MainActor @Suite struct KeyboardPartsTests {
    private let fits: [KeyboardFit] = [.phone, .phoneWide, .pad]

    private func fit(_ view: some View, width: CGFloat, height: CGFloat = 1_000) -> CGSize {
        let room = CGSize(width: width, height: height)
        #if os(macOS)
        return NSHostingController(rootView: view).sizeThatFits(in: room)
        #else
        return UIHostingController(rootView: view).sizeThatFits(in: room)
        #endif
    }

    private func keyboard(_ fit: KeyboardFit, isListening: Bool) -> some View {
        LetterKeyboard(fit: fit, isListening: isListening, openPuma: {}, dictate: {}) {
            LetterKeys(lines: KeyLayout.lines(.capitals, kind: .letters, showsGlobe: false), plane: .capitals, returnWord: nil, touch: .idle, send: { _ in }, act: { _ in })
        } listening: {
            ListeningKeys(levels: [0.2, 0.8], words: "Move the design review to Thursday", microphone: "ACME Microphone", cancel: {}, finish: {})
        }
    }

    @Test func theKeyboardIsAsTallWhileItListensAsIdleSoNothingMoves() {
        for fit in fits {
            #expect(self.fit(keyboard(fit, isListening: false), width: 400) == CGSize(width: 400, height: fit.height), "\(fit)")
            #expect(self.fit(keyboard(fit, isListening: true), width: 400) == CGSize(width: 400, height: fit.height), "\(fit)")
        }
    }

    @Test func eachSizeOfKeyboardHasItsOwnKeysAndRoundButtons() {
        #expect(fits.map(\.dot) == [.key, .keyWide, .keyPad])
        #expect(fits.map(\.height) == [Metrics.Keys.keyboard, Metrics.Keys.keyboardWide, Metrics.Keys.keyboardPad])
        #expect(fits.map(\.key) == [Metrics.Keys.letter, Metrics.Keys.letterWide, Metrics.Keys.letterPad])
        for fit in fits { #expect(fit.bar + 4 * (fit.key + fit.gap) == fit.height, "\(fit): the bar and four rows fill it") }
    }

    #if !os(macOS)
    @Test func theSizeClassesTellAPhoneUprightOnItsSideAndAnIPad() {
        #expect(KeyboardFit(horizontal: .compact, vertical: .regular) == .phone)
        #expect(KeyboardFit(horizontal: .compact, vertical: .compact) == .phoneWide)
        #expect(KeyboardFit(horizontal: .regular, vertical: .compact) == .phoneWide)
        #expect(KeyboardFit(horizontal: .regular, vertical: .regular) == .pad)
    }
    #endif

    /// Every field's keys fill the keyboard: the bar and four rows, idle, with a pad of digits or the letters.
    @Test func everyFieldsKeysFillTheKeyboard() {
        for kind: Field.Kind in [.letters, .email, .web, .digits] {
            let keys = LetterKeys(lines: KeyLayout.lines(.small, kind: kind, showsGlobe: true), plane: .small, returnWord: "go", touch: .idle, send: { _ in }, act: { _ in })
            #expect(fit(keys.environment(\.keyboardFit, .phone), width: 400).height == 4 * (KeyboardFit.phone.key + KeyboardFit.phone.gap), "\(kind)")
        }
    }

    /// The keys stand where their places are, over one another's rows, never stacked one under the other.
    @Test func theKeysStandInTheirRows() {
        let rowHeight = Double(KeyboardFit.phone.key + KeyboardFit.phone.gap)
        let spots = KeyLayout.spots(KeyLayout.lines(.small, kind: .letters, showsGlobe: true), width: 400, rowHeight: rowHeight)
        let grid = KeyGrid(spots: spots, plane: .small, returnWord: nil, act: { _ in }).environment(\.keyboardFit, .phone)
        #expect(abs(fit(grid, width: 400, height: 10_000).height - 4 * rowHeight) < 1)
    }

    /// What VoiceOver says for each key: its letter, or what it does, as the system's keyboard says it.
    @Test func eachKeyHasTheNameTheSystemsKeyboardGivesIt() {
        #expect(KeyCap.named(.text("q"), plane: .small) == "q")
        #expect(KeyCap.named(.shift, plane: .locked) == "Shift" && KeyCap.named(.shift, plane: .figures) == "Symbols")
        #expect(KeyCap.named(.shift, plane: .symbols) == "Numbers" && KeyCap.named(.flip, plane: .small) == "Numbers")
        #expect(KeyCap.named(.flip, plane: .figures) == "Letters" && KeyCap.named(.newLine, plane: .small) == "Return")
        #expect(KeyCap.named(.space, plane: .small) == "Space" && KeyCap.named(.globe, plane: .small) == "Next keyboard")
    }

    /// A finger on the keys, as the touch hears it: the nearest key where it lands, the way the held space went, and a
    /// touch iOS takes away is a cancel, so a held key types nothing more.
    @Test func aFingerOnTheKeysIsWhatTheTouchHears() {
        let spots = KeyLayout.spots(KeyLayout.lines(.small, kind: .letters, showsGlobe: false), width: 400, rowHeight: 50)
        #expect(LetterKeys.event(for: .down(CGPoint(x: 20, y: 25)), touch: .idle, spots: spots, width: 400) == .down(.text("q")))
        #expect(LetterKeys.event(for: .down(CGPoint(x: 60, y: 25)), touch: .pressing(.text("q")), spots: spots, width: 400) == .down(.text("w")))
        #expect(LetterKeys.event(for: .moved(CGPoint(x: 60, y: 25), from: CGPoint(x: 20, y: 25)), touch: .pressing(.text("q")), spots: spots, width: 400) == .over(.text("w")))
        #expect(LetterKeys.event(for: .moved(CGPoint(x: 38, y: 190), from: CGPoint(x: 20, y: 190)), touch: .moving(moved: 0), spots: spots, width: 400) == .slide(18))
        #expect(LetterKeys.event(for: .moved(CGPoint(x: 60, y: 25), from: .zero), touch: .deleting(repeats: 3), spots: spots, width: 400) == nil)
        #expect(LetterKeys.event(for: .up, touch: .deleting(repeats: 3), spots: spots, width: 400) == .up)
        #expect(LetterKeys.event(for: .cancelled, touch: .deleting(repeats: 3), spots: spots, width: 400) == .cancel)
    }

    /// ✓ does something only once Puma said it listens, as the dictation lets it: before, it is off and ✕ still goes;
    /// while Puma writes the words down, neither does more.
    @Test func theTickIsOnOnlyWhilePumaListens() {
        let ask = KeyboardDictation.Ask(id: UUID(), readyUntil: .at(Date())), heard = KeyboardDictation.Heard(words: "Move", levels: [])
        #expect(KeyboardPage.step(.listening(ask, heard: nil)) == .waiting)
        #expect(KeyboardPage.step(.listening(ask, heard: heard)) == .listening)
        #expect(KeyboardPage.step(.writing(ask, heard: heard)) == .writing)
        #expect(!ListeningKeys.Step.waiting.canFinish && ListeningKeys.Step.waiting.canCancel)
        #expect(ListeningKeys.Step.listening.canFinish && ListeningKeys.Step.listening.canCancel)
        #expect(!ListeningKeys.Step.writing.canFinish && !ListeningKeys.Step.writing.canCancel)
    }

    /// The bar says why a tap started nothing: Puma taking notes, or no microphone; and Puma getting ready.
    @Test func theBarSaysWhyTheMicStartedNothing() {
        #expect(KeyboardPage.mic(.failed(.closed(.busy))) == .busy)
        #expect(KeyboardPage.mic(.failed(.closed(.noMicrophone))) == .noMicrophone)
        #expect(KeyboardPage.mic(.gettingReady) == .gettingReady)
        #expect(KeyboardPage.mic(.failed(.noAnswer)) == .ready && KeyboardPage.mic(.idle(readyUntil: nil)) == .ready)
        #expect(KeyboardMic.busy.note != nil && KeyboardMic.noMicrophone.note != nil && KeyboardMic.ready.note == nil)
    }

    /// A pressed key takes the other fill, as the system's do: a letter greys, a key that types no letter lights up.
    @Test func aPressedKeyTakesTheOtherFill() {
        #expect(KeyCap.fill(isLetter: true, isPressed: false) == Palette.Keys.letter)
        #expect(KeyCap.fill(isLetter: true, isPressed: true) == Palette.Keys.special)
        #expect(KeyCap.fill(isLetter: false, isPressed: false) == Palette.Keys.special)
        #expect(KeyCap.fill(isLetter: false, isPressed: true) == Palette.Keys.letter)
    }

    /// The live words are handed only their end, from the start of a word: a long dictation is not laid out whole.
    @Test func liveWordsTakeOnlyTheirEnd() {
        let long = String(repeating: "Move the design review to Thursday. ", count: 40) + "Bring the blue folder"
        let end = Word.newest(long, most: LiveWords.mostCharacters)
        #expect(end.count <= LiveWords.mostCharacters && end.count > LiveWords.mostCharacters - 20)
        #expect(end.hasSuffix("Bring the blue folder") && long.contains(" " + end))
        #expect(Word.newest("Bring the blue folder", most: LiveWords.mostCharacters) == "Bring the blue folder")
    }

    /// VoiceOver offers a letter's accents, as a held finger does; keys without accents offer none.
    @Test func voiceOverOffersALettersAccents() {
        #expect(KeyCap.accents(of: .text("e")) == ["è", "é", "ê", "ë"])
        #expect(KeyCap.accents(of: .text("N")) == ["Ñ"])
        #expect(KeyCap.accents(of: .text("q")).isEmpty && KeyCap.accents(of: .delete).isEmpty)
    }

    /// While Puma listens the letters are not built at all, nor the pane while the letters show.
    @Test func onlyTheSideThatShowsIsBuilt() {
        var letters = 0, panes = 0
        for isListening in [true, false] {
            _ = fit(LetterKeyboard(fit: .phone, isListening: isListening, openPuma: {}, dictate: {}) {
                let _ = letters += 1
                Color.clear
            } listening: {
                let _ = panes += 1
                Color.clear
            }, width: 400)
            #expect(isListening ? letters == 0 && panes > 0 : letters > 0, "listening \(isListening): letters \(letters), panes \(panes)")
        }
    }

    @Test func theKeyboardStandsOnItsOwnGreyGlassWithASolidGroundForLessTransparency() {
        #expect(GlassTint.keys.tint == Palette.Keys.ground)
        #expect(Surface.glass(.keys).fill == Palette.Keys.ground)
        #expect(GlassLook(.keys, isSolid: true, isStill: false) == .solid)
        #expect(GlassLook(.keys, isSolid: false, isStill: false) == .glass(answersTouch: false))
    }

    @Test func theKeyboardsBarsAreLargerAndInThePagesInkWhileTheIslandsStayAsTheyWere() {
        #expect(SoundBars.Look.keys.fill == Palette.ink)
        #expect(SoundBars.Look.dictating.fill == Palette.Island.ink)
        #expect(SoundBars.Look.noting.fill == Palette.Island.voice)
        for look: SoundBars.Look in [.dictating, .noting] {
            #expect([look.thin, look.quiet, look.loud, look.gap] == [Metrics.Island.bar, Metrics.Island.quietBar, Metrics.Island.loudBar, Space.xxs])
        }
        #expect([SoundBars.Look.keys.thin, SoundBars.Look.keys.quiet, SoundBars.Look.keys.loud] == [Metrics.Keys.soundBar, Metrics.Keys.quietBar, Metrics.Keys.loudBar])
    }

    @Test func liveWordsOnTheKeyboardTakeAtMostThreeLines() {
        let line = fit(LiveWords("Thursday", in: .keys), width: 300).height
        let long = String(repeating: "Move the design review to Thursday and the launch to Friday. ", count: 6)
        let words = fit(LiveWords(long, in: .keys), width: 300).height
        #expect(words > 2 * line && words < 3 * line + line / 2, "one line \(line), words \(words)")
        let sheet = fit(LiveWords(long, in: .sheet), width: 300).height
        #expect(sheet > 2 * line && sheet < 4 * line, "sheet \(sheet)")
        let short = fit(LiveWords(long, in: .keys), width: 300, height: line * 2.5).height
        #expect(abs(short - 2 * line) < 1, "room for two and a half lines shows two whole ones: \(short)")
    }

    /// The words keep their newest whole lines: as many as fit, three at most, one at least, and no more than they have.
    @Test func theWordsKeepTheirNewestWholeLines() {
        #expect(NewestLines.height(text: 100, line: 20, room: nil, most: 3) == 60)
        #expect(NewestLines.height(text: 100, line: 20, room: 50, most: 3) == 40)
        #expect(NewestLines.height(text: 100, line: 20, room: 5, most: 3) == 20)
        #expect(NewestLines.height(text: 20, line: 20, room: nil, most: 3) == 20)
        #expect(NewestLines.height(text: 30, line: 0, room: nil, most: 3) == 30)
        // Five lines in a room of three: the text starts two lines above the room, so its last three lines show.
        #expect(NewestLines.top(text: 100, in: CGRect(x: 0, y: 10, width: 300, height: 60)) == -30)
        #expect(NewestLines.top(text: 20, in: CGRect(x: 0, y: 10, width: 300, height: 20)) == 10)
    }

    @Test func inANarrowBlackBarTheWordsGoWholeBeforeTheTimeDoes() {
        let bar = LiveWords("New note", in: .bar(time: "0:46"))
        let time = fit(bar, width: 1)
        let both = fit(bar, width: 400)
        #expect(both.width > time.width + 30, "time \(time), both \(both)")
        #expect(fit(bar, width: both.width - 1) == time, "never cut to a part of the words")
        #expect(fit(bar, width: both.width) == both)
    }
}
