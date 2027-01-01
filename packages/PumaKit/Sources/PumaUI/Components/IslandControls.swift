import SwiftUI

/// The one round button: beside the camera while it records, on the pill at the side, and on the iPhone's keyboard and
/// pages, where it stands in glass.
public struct IslandDot: View {
    public enum Look { case cancel, finish, stop, open, close, dictate, record, menu }
    /// What it stands on: the black of the island and the pill, or a page or the keyboard of the iPhone, in glass.
    public enum Ground { case island, glass }
    private let look: Look
    private let size: Metrics.Dot
    private let ground: Ground
    private let act: () -> Void
    /// Grows with the person's text size on the iPhone; the Mac and the island keep theirs.
    @ScaledMetric(relativeTo: .body) private var scale: CGFloat = 1

    public init(_ look: Look, size: Metrics.Dot = .island, ground: Ground = .island, act: @escaping () -> Void) {
        self.look = look
        self.size = size
        self.ground = ground
        self.act = act
    }

    private var name: String {
        switch look {
        case .cancel: "Cancel"
        case .finish: ground == .island ? "Finish and paste" : "Done"
        case .stop: "Stop"
        case .open: "Open the note"
        case .close: "Close"
        case .dictate: "Dictate"
        case .record: "Record"
        case .menu: "Open Puma"
        }
    }

    private var symbol: String? {
        switch look {
        case .cancel, .close: "xmark"
        case .finish: "checkmark"
        case .stop, .record, .menu: nil
        case .open: "arrow.up.right"
        case .dictate: "mic.fill"
        }
    }

    /// The glass of each look on the iPhone: the one that matters strong, the record button dark, the rest clear.
    var tint: GlassTint {
        switch look {
        case .finish, .dictate: .strong
        case .record: .dark
        case .cancel, .stop, .open, .close, .menu: .clear
        }
    }

    @ViewBuilder private var glyph: some View {
        if let symbol {
            // lint:allow edge-icon measured below: against the dot's fill on the island, against its glass on the iPhone
            Image(systemName: symbol).font(Typeface.symbol(size.glyph * factor, size.weight))
        } else {
            switch look {
            case .record: Circle().fill(Palette.Island.stop).frame(width: size.mark * factor, height: size.mark * factor)
            case .menu: BrandMark()
            default: RoundedRectangle(cornerRadius: Space.xxs).fill(Palette.Island.stop).frame(width: size.mark * factor, height: size.mark * factor)
            }
        }
    }

    private var factor: CGFloat { ground == .glass ? scale : 1 }

    public var body: some View {
        switch ground {
        case .island:
            Button(action: act) { glyph.frame(width: size.circle, height: size.circle).edgeIcon(name) }
                .buttonStyle(IslandFillStyle(isBright: look == .finish, shape: Circle())).accessibilityLabel(name).help(name)
        case .glass:
            Button(action: act) {
                glyph.foregroundStyle(tint.ink).edgeIcon(name).frame(width: size.circle * scale, height: size.circle * scale)
                    .surface(.glass(tint.live), in: Circle()).frame(minWidth: Metrics.touch, minHeight: Metrics.touch).contentShape(.rect)
            }
            .buttonStyle(DotPress()).accessibilityLabel(name).help(name)
        }
    }
}

/// A round button on the iPhone dims while it is held; its glass also answers the touch, while motion is welcome.
private struct DotPress: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View { configuration.label.opacity(configuration.isPressed ? Opacity.pressed : 1) }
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
        IslandDot(.close, size: .close, act: close).padding(Space.xxs).overlay {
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
