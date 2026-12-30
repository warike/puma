import AppKit
import SwiftUI

/// Moves the springs of a shape, once for each frame of the screen, until it is still.
@MainActor @Observable final class LiquidMotion {
    private(set) var spring: LiquidSpring
    @ObservationIgnored private var link: CADisplayLink?
    @ObservationIgnored private var last: CFTimeInterval = 0

    init(_ outline: LiquidOutline) { spring = LiquidSpring(outline) }

    /// `isStill`: the person asked for less motion, so it jumps.
    func move(to outline: LiquidOutline, isStill: Bool) {
        spring.aim(at: outline)
        if isStill { spring.jump() }
        guard !spring.isSettled, link == nil else { return }
        last = CACurrentMediaTime()
        let link = NSScreen.main?.displayLink(target: self, selector: #selector(step))
        link?.add(to: .main, forMode: .common)
        self.link = link
        if link == nil { spring.jump() }
    }

    @objc private func step(_ link: CADisplayLink) {
        spring.advance(by: link.timestamp - last)
        last = link.timestamp
        if spring.isSettled { stop() }
    }

    func stop() {
        link?.invalidate()
        link = nil
    }
}

/// The black shape at the top of the screen, and what is in it.
public struct LiquidStage<Content: View>: View {
    private let outline: LiquidOutline
    private let icons: [LiquidIcon]
    private let content: Content
    @State private var motion: LiquidMotion
    @Environment(\.accessibilityReduceMotion) private var isStill

    /// `icons`: the same ones at rest and in the open row, so they travel. None while something else is shown.
    public init(_ outline: LiquidOutline, icons: [LiquidIcon], @ViewBuilder content: () -> Content) {
        self.outline = outline
        self.icons = icons
        self.content = content()
        // lint:allow state-init-call the first outline only; later ones arrive through onChange
        _motion = State(wrappedValue: LiquidMotion(outline))
    }

    public var body: some View {
        let shape = LiquidShape(spring: motion.spring)
        ZStack(alignment: .top) {
            shape.fill(Palette.Island.fill)
            content.frame(width: outline.content, height: outline.depth, alignment: .top)
            if !icons.isEmpty { LiquidIcons(icons: icons, spring: motion.spring).transition(.veil) }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top).clipShape(shape)
        .onChange(of: outline) { motion.move(to: outline, isStill: isStill) }
        .onDisappear { motion.stop() }
    }
}

/// A form of the island comes out of the blur, and goes back into it.
struct Veil: ViewModifier {
    let isUp: Bool

    func body(content: Content) -> some View { content.opacity(isUp ? 1 : 0).blur(radius: isUp ? 0 : Space.xs).offset(y: isUp ? 0 : -Space.xs) }
}

extension AnyTransition {
    @MainActor public static var veil: AnyTransition {
        let change = AnyTransition.modifier(active: Veil(isUp: false), identity: Veil(isUp: true))
        let come = Animation.easeOut(duration: Motion.appear).delay(Motion.wait)
        return .asymmetric(insertion: change.animation(come), removal: change.animation(.easeOut(duration: Motion.leave)))
    }
}
