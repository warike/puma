@testable import PumaUI
import SwiftUI
import Testing
#if os(macOS)
import AppKit
#else
import UIKit
#endif

/// The one glass and the one round button: a finger finds every round button on the iPhone, the island's keep the size the
/// Mac draws them in, and glass stands on a solid ground for someone who asked for less transparency.
@MainActor @Suite struct GlassTests {
    private let phoneDots: [Metrics.Dot] = [.keyWide, .mark, .key, .keyPad, .record]
    private let looks: [IslandDot.Look] = [.cancel, .finish, .stop, .open, .close, .dictate, .record, .menu]

    private func fit(_ view: some View) -> CGSize {
        let room = CGSize(width: 400, height: 400)
        #if os(macOS)
        return NSHostingController(rootView: view).sizeThatFits(in: room)
        #else
        return UIHostingController(rootView: view).sizeThatFits(in: room)
        #endif
    }

    @Test func everyRoundButtonOnThePhoneIsBigEnoughForAFinger() {
        for dot in phoneDots {
            for look in looks {
                let size = fit(IslandDot(look, size: dot, ground: .glass) {})
                #expect(size.width >= Metrics.touch && size.height >= Metrics.touch, "\(look) at \(dot.circle): \(size)")
            }
        }
    }

    @Test func aRoundButtonLargerThanAFingerKeepsItsOwnSize() {
        #expect(fit(IslandDot(.record, size: .record, ground: .glass) {}) == CGSize(width: Metrics.Dot.record.circle, height: Metrics.Dot.record.circle))
    }

    @Test func theIslandsRoundButtonsKeepTheSizeTheMacDrawsThemIn() {
        for (dot, circle) in [(Metrics.Dot.island, Metrics.Island.dot), (.side, Metrics.Side.dot), (.close, Metrics.Island.close)] {
            for look in looks { #expect(fit(IslandDot(look, size: dot) {}) == CGSize(width: circle, height: circle), "\(look) at \(circle)") }
        }
    }

    @Test func theOneThatMattersIsStrongTheRecordButtonDarkTheRestClear() {
        #expect(IslandDot(.finish, ground: .glass) {}.tint == .strong)
        #expect(IslandDot(.dictate, ground: .glass) {}.tint == .strong)
        #expect(IslandDot(.record, ground: .glass) {}.tint == .dark)
        for look: IslandDot.Look in [.cancel, .stop, .open, .close, .menu] { #expect(IslandDot(look, ground: .glass) {}.tint == .clear, "\(look)") }
    }

    @Test func glassStandsOnASolidGroundWithLessTransparency() {
        #expect(Surface.glass(.clear).fill == Palette.card)
        #expect(Surface.glass(.clear).line == Palette.edge)
        #expect(Surface.glass(.strong).fill == Palette.strong)
        #expect(Surface.glass(.dark).fill == Palette.Island.fill)
        #expect(Surface.glass(.dark).line == Palette.Island.line)
        #expect(Surface.glass(.dark).shadow.opacity == 0)
    }

    @Test func onlyWhatCanBePressedAnswersATouch() {
        for tint: GlassTint in [.clear, .strong, .dark] {
            #expect(!tint.isLive)
            #expect(tint.live.isLive)
            #expect(tint.live.tint == tint.tint && tint.live.solid == tint.solid && tint.live.ink == tint.ink)
        }
    }
}
