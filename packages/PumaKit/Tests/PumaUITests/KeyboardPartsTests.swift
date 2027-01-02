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
            LetterKeys(showsGlobe: false, type: { _ in }, act: { _ in })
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

    @Test func everyRowOfKeysEndsAtTheRightEdgeAsTheTopRowDoes() {
        let width: CGFloat = 380
        let rows: [(units: [Double], inset: Double)] = [
            ([1.5] + Array(repeating: 1, count: 7) + [1.5], 0),
            ([1.5] + Array(repeating: 7.0 / 5, count: 5) + [1.5], 0),
            ([2.5, 5, 2.5], 0),
            ([1.25, 1.25, 5, 2.5], 0),
        ]
        for row in rows {
            let places = KeyRow.places(units: row.units, inset: row.inset, width: width)
            let end = places.last.map { $0.x + $0.width } ?? 0
            #expect(abs(end - width * (row.inset == 0 ? 1 : 0.95)) < 0.01, "\(row.units): ends at \(end)")
            #expect(zip(places, places.dropFirst()).allSatisfy { abs($0.x + $0.width - $1.x) < 0.01 }, "\(row.units): no hole between keys")
        }
        #expect(KeyRow.places(units: [1], inset: 0.5, width: width).first?.x == width / 20)
    }

    /// The first two rows of every plane stand in the middle: nine letters inset by half a key, ten figures not at all.
    @Test func theFirstTwoRowsOfEveryPlaneStayBetweenTheEdges() {
        let width: CGFloat = 380
        for plane: KeyPlane in [.capitals, .small, .figures, .symbols] {
            for keys in plane.rows.prefix(2) {
                let places = KeyRow.places(units: keys.map { _ in 1 }, inset: KeyRow.inset(keys: keys.count), width: width)
                let start = places.first?.x ?? -1, end = places.last.map { $0.x + $0.width } ?? -1
                #expect(start >= 0 && end <= width + 0.01 && abs(start - (width - end)) < 0.01, "\(plane) \(keys.joined()): \(start)…\(end)")
            }
        }
        #expect(KeyRow.inset(keys: 9) == 0.5 && KeyRow.inset(keys: 10) == 0)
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
