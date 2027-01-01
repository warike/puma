@testable import PumaUI
import SwiftUI
import Testing
#if os(macOS)
import AppKit
#else
import UIKit
#endif

/// The one glass and the round button: on the iPhone a finger finds every round button and the one that matters is
/// strong; on the Mac it keeps the size it had; glass gives way to a solid ground, and its touch to stillness.
@MainActor @Suite struct GlassTests {
    private let faces: [RoundButton.Face] = [.symbol("mic.fill"), .symbol("xmark"), .record, .mark]

    private func fit(_ view: some View) -> CGSize {
        let room = CGSize(width: 400, height: 400)
        #if os(macOS)
        return NSHostingController(rootView: view).sizeThatFits(in: room)
        #else
        return UIHostingController(rootView: view).sizeThatFits(in: room)
        #endif
    }

    #if os(macOS)
    @Test func theMacsRoundButtonsKeepTheirSize() {
        #expect(fit(RoundButton("arrow.up", "Ask", isMain: true) {}) == CGSize(width: Metrics.iconButton, height: Metrics.iconButton))
        #expect(fit(RoundButton("arrow.down", "Jump to bottom") {}) == CGSize(width: Metrics.largeControl, height: Metrics.largeControl))
    }
    #else
    @Test func everyRoundButtonOnThePhoneIsBigEnoughForAFinger() {
        for size: Metrics.Dot in [.keyWide, .key, .keyPad, .record] {
            for face in faces {
                for tone: RoundButton.Tone in [.plain, .main, .dark] {
                    let fit = fit(RoundButton(face, "A", tone: tone, size: size) {})
                    #expect(fit.width >= Metrics.touch && fit.height >= Metrics.touch, "\(face) \(tone) at \(size.circle): \(fit)")
                }
            }
        }
    }

    @Test func aRoundButtonLargerThanAFingerKeepsItsOwnSize() {
        #expect(fit(RoundButton(.record, "Record", tone: .dark, size: .record) {}) == CGSize(width: Metrics.Dot.record.circle, height: Metrics.Dot.record.circle))
    }

    @Test func theOneThatMattersIsStrongTheRecordButtonDarkTheRestClear() {
        #expect(RoundButton(.symbol("checkmark"), "Done", tone: .main, size: .key) {}.tint == .strong)
        #expect(RoundButton(.record, "Record", tone: .dark, size: .record) {}.tint == .dark)
        #expect(RoundButton(.symbol("xmark"), "Cancel", size: .key) {}.tint == .clear)
        #expect(RoundButton("arrow.up", "Ask", isMain: true) {}.tint == .strong)
    }
    #endif

    @Test func glassGivesWayToASolidGroundWithLessTransparency() {
        for tint: GlassTint in [.clear, .strong, .dark, GlassTint.clear.live, GlassTint.dark.live] {
            #expect(GlassLook(tint, isSolid: true, isStill: false) == .solid)
            #expect(GlassLook(tint, isSolid: true, isStill: true) == .solid)
        }
        #expect(Surface.glass(.clear).fill == Palette.card)
        #expect(Surface.glass(.clear).line == Palette.edge)
        #expect(Surface.glass(.strong).fill == Palette.strong)
        #expect(Surface.glass(.dark).fill == Palette.Island.fill)
        #expect(Surface.glass(.dark).line == Palette.Island.line)
        #expect(Surface.glass(.dark).shadow.opacity == 0)
    }

    @Test func onlyAControlsGlassAnswersATouchAndOnlyWhileMotionIsWelcome() {
        for tint: GlassTint in [.clear, .strong, .dark] {
            #expect(GlassLook(tint, isSolid: false, isStill: false) == .glass(answersTouch: false))
            #expect(GlassLook(tint.live, isSolid: false, isStill: false) == .glass(answersTouch: true))
            #expect(GlassLook(tint.live, isSolid: false, isStill: true) == .glass(answersTouch: false))
            #expect(tint.live.tint == tint.tint && tint.live.solid == tint.solid && tint.live.ink == tint.ink && tint.live.line == tint.line)
        }
    }
}
