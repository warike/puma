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
    /// Each face in each tone once, at the smallest size, and each size once: the fit depends on the size alone, so the
    /// whole grid would only hold the main actor longer. Between two buttons the main actor is given back.
    @Test func everyRoundButtonOnThePhoneIsBigEnoughForAFinger() async {
        let smallest = Metrics.Dot.keyWide
        let cases = faces.flatMap { face in [RoundButton.Tone.plain, .main, .dark].map { (face, $0, smallest) } }
            + [Metrics.Dot.keyWide, .key, .keyPad, .record].map { (faces[0], RoundButton.Tone.plain, $0) }
        for (face, tone, size) in cases {
            let fit = fit(RoundButton(face, "A", tone: tone, size: size) {})
            #expect(fit.width >= Metrics.touch && fit.height >= Metrics.touch, "\(face) \(tone) at \(size.circle): \(fit)")
            await Task.yield()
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

    /// Puma's mark on a strong or dark button is drawn in the ink of that button, not in the page's ink it would vanish in.
    @Test func theMarkTakesTheInkOfItsButton() throws {
        let renderer = ImageRenderer(content: BrandMark(ink: Palette.white).padding(Space.xs).background(Palette.scrim))
        renderer.scale = 2
        let image = try #require(renderer.cgImage)
        let width = image.width, height = image.height
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        let context = try #require(CGContext(data: &pixels, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                                             space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        let bright = stride(from: 0, to: pixels.count, by: 4).filter { pixels[$0] > 200 && pixels[$0 + 1] > 200 && pixels[$0 + 2] > 200 }.count
        #expect(bright > width, "bright pixels: \(bright)")
    }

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
