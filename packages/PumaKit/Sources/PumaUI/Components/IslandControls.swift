import SwiftUI

/// A round button beside the camera while it records.
public struct IslandDot: View {
    public enum Look { case cancel, finish, stop, open, close }
    private let look: Look
    private let size: CGFloat
    private let act: () -> Void

    public init(_ look: Look, size: CGFloat = Metrics.Island.dot, act: @escaping () -> Void) {
        self.look = look
        self.size = size
        self.act = act
    }

    private var name: String {
        switch look {
        case .cancel: "Cancel"
        case .finish: "Finish and paste"
        case .stop: "Stop"
        case .open: "Open the note"
        case .close: "Close"
        }
    }

    private var symbol: String? {
        switch look {
        case .cancel, .close: "xmark"
        case .finish: "checkmark"
        case .stop: nil
        case .open: "arrow.up.right"
        }
    }

    @ViewBuilder private var glyph: some View {
        if let symbol {
            // lint:allow edge-icon the dot around it is measured, in the body: its fill is the light behind the glyph
            Image(systemName: symbol)
        } else {
            RoundedRectangle(cornerRadius: Space.xxs).fill(Palette.Island.stop).frame(width: Metrics.Island.stop, height: Metrics.Island.stop)
        }
    }

    public var body: some View {
        Button(action: act) { glyph.font(Typeface.symbol(10, .bold)).frame(width: size, height: size).edgeIcon(name) }
            .buttonStyle(IslandFillStyle(isBright: look == .finish, shape: Circle())).accessibilityLabel(name).help(name)
    }
}

/// The button of a card on the island.
public struct IslandAction: View {
    private let name: String
    private let isMain: Bool
    private let act: () -> Void

    public init(_ name: String, isMain: Bool = false, act: @escaping () -> Void) {
        self.name = name
        self.isMain = isMain
        self.act = act
    }

    public var body: some View {
        Button(action: act) { Text(name).font(Typeface.button).lineLimit(1).padding(.horizontal, Space.l).frame(height: Metrics.Island.action) }
            .buttonStyle(IslandFillStyle(isBright: isMain, shape: Capsule()))
    }
}

/// The fill of a control on the island, which lights up and grows a little under the pointer.
private struct IslandFill<Outline: Shape>: ViewModifier {
    let isBright: Bool
    let shape: Outline
    @State private var isPointed = false

    private var fill: Color {
        if isBright { return isPointed ? Palette.Island.ink : Palette.Island.bright }
        return isPointed ? Palette.Island.buttonLit : Palette.Island.button
    }

    func body(content: Content) -> some View {
        content.foregroundStyle(isBright ? Palette.Island.onBright : Palette.Island.ink).background(fill, in: shape).contentShape(shape)
            .scaleEffect(isPointed ? 1.06 : 1).animation(.spring(duration: Motion.recolour, bounce: 0.4), value: isPointed)
            .onHover { isPointed = $0 }
    }
}

private struct IslandFillStyle<Outline: Shape>: ButtonStyle {
    let isBright: Bool
    let shape: Outline

    func makeBody(configuration: Configuration) -> some View {
        configuration.label.modifier(IslandFill(isBright: isBright, shape: shape)).opacity(configuration.isPressed ? Opacity.pressed : 1)
    }
}

/// What a card is about: a call or a microphone that was noticed.
public struct IslandMark: View {
    public enum Look: String { case call = "video.fill", microphone = "mic.fill" }
    private let look: Look

    public init(_ look: Look) { self.look = look }

    public var body: some View {
        Image(systemName: look.rawValue).font(Typeface.symbol(17)).edgeIcon("\(look)").foregroundStyle(Palette.Island.ink).accessibilityHidden(true)
    }
}

/// The cross that closes a card, in the time left until the card closes by itself. The time stands still while `isHeld`,
/// and then starts again.
public struct CloseRing: View {
    private let seconds: Double
    private let isHeld: Bool
    private let close: () -> Void
    @State private var isOver = false

    public init(seconds: Double, isHeld: Bool, close: @escaping () -> Void) {
        self.seconds = seconds
        self.isHeld = isHeld
        self.close = close
    }

    public var body: some View {
        IslandDot(.close, size: Metrics.Island.close, act: close).padding(Space.xxs).overlay {
            Circle().trim(from: 0, to: isOver ? 0 : 1)
                .stroke(Palette.Island.bright, style: StrokeStyle(lineWidth: Metrics.Island.spinnerLine, lineCap: .round)).rotationEffect(.degrees(-90))
                .animation(.linear(duration: isOver ? seconds : Motion.recolour), value: isOver).allowsHitTesting(false).accessibilityHidden(true)
        }
        .onChange(of: isHeld, initial: true) { isOver = !isHeld }
    }
}

/// The time left to change your mind, running out along the bottom.
public struct TimeLeft: View {
    private let seconds: Double
    @State private var isOver = false

    public init(seconds: Double) { self.seconds = seconds }

    public var body: some View {
        Capsule().fill(Palette.Island.bright).frame(height: Metrics.Island.timeLeft).scaleEffect(x: isOver ? 0 : 1, anchor: .leading)
            .animation(.linear(duration: seconds), value: isOver).onAppear { isOver = true }.accessibilityHidden(true)
    }
}

/// Two sides with the camera between them.
public struct Wings<Left: View, Right: View>: View {
    private let left: Left
    private let right: Right

    public init(@ViewBuilder left: () -> Left, @ViewBuilder right: () -> Right) {
        self.left = left()
        self.right = right()
    }

    public var body: some View {
        HStack(spacing: 0) {
            HStack(spacing: Space.s) { left }.frame(width: Metrics.Island.wing)
            Spacer(minLength: 0)
            HStack(spacing: Space.s) { right }.frame(width: Metrics.Island.wing)
        }
        .arrives(.veil)
    }
}
