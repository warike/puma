#if os(macOS)
import AppKit
#endif
import SwiftUI

/// Moves the springs of a shape, once for each frame of the screen, until it is still.
@MainActor @Observable final class LiquidMotion {
    private(set) var spring: LiquidSpring
    #if os(macOS)
    @ObservationIgnored private var link: CADisplayLink?
    #endif
    @ObservationIgnored private var last: CFTimeInterval = 0

    init(_ outline: LiquidOutline) { spring = LiquidSpring(outline) }

    /// `isStill`: the person asked for less motion, so it jumps.
    func move(to outline: LiquidOutline, isStill: Bool) {
        spring.aim(at: outline)
        #if os(macOS)
        // A display that sleeps never ticks and shows nothing, even when it fell asleep on the way: there, and with no
        // display at all, the shape takes its new form at once.
        guard !isStill, let screen = NSScreen.main, !screen.isAsleep else {
            stop()
            return spring.jump()
        }
        guard !spring.isSettled, link == nil else { return }
        last = CACurrentMediaTime()
        let link = screen.displayLink(target: self, selector: #selector(step))
        link.add(to: .main, forMode: .common)
        self.link = link
        #else
        // The phone shows no notch: the shape takes its new form at once.
        _ = isStill
        spring.jump()
        #endif
    }

    #if os(macOS)

    @objc private func step(_ link: CADisplayLink) {
        spring.advance(by: link.timestamp - last)
        last = link.timestamp
        if spring.isSettled { stop() }
    }

    func stop() {
        link?.invalidate()
        link = nil
    }
    #else
    func stop() {}
    #endif
}

#if os(macOS)
extension NSScreen {
    fileprivate var isAsleep: Bool {
        (deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID).map { CGDisplayIsAsleep($0) != 0 } ?? false
    }
}
#endif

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
            if !icons.isEmpty { LiquidIcons(icons: icons, spring: motion.spring).arrives(.veil) }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top).clipShape(shape).edgeShape(shape)
        .onChange(of: outline) { motion.move(to: outline, isStill: isStill) }
        .onDisappear { motion.stop() }
    }
}
