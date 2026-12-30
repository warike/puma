import SwiftUI

/// What can be started from the island: a bare glyph beside the camera while it rests, a named disc once the pointer is on it.
public struct IslandChoice: View {
    public enum Look { case glyph, disc }
    private let symbol: String
    private let name: String
    private let look: Look
    private let act: () -> Void

    public init(_ symbol: String, _ name: String, look: Look = .disc, act: @escaping () -> Void) {
        self.symbol = symbol
        self.name = name
        self.look = look
        self.act = act
    }

    /// What else can be done.
    public static func more(act: @escaping () -> Void) -> IslandChoice { IslandChoice("ellipsis", "More", act: act) }

    public var body: some View {
        switch look {
        case .glyph:
            Button(action: act) { Image(systemName: symbol).font(Typeface.symbol(13)).frame(width: Metrics.Island.icon.width, height: Metrics.Island.icon.height) }
                .buttonStyle(IslandGlyphStyle()).accessibilityLabel(name)
        case .disc: Button(action: act) { disc }.buttonStyle(.plain)
        }
    }

    private var disc: some View {
        VStack(spacing: Space.s) {
            Image(systemName: symbol).font(Typeface.symbol(17)).frame(width: Metrics.Island.bubble, height: Metrics.Island.bubble)
                .modifier(IslandFill(isBright: false, isQuiet: true, shape: Circle()))
            Text(name).font(Typeface.smallStrong)
        }
        .foregroundStyle(Palette.Island.ink).frame(width: Metrics.Island.bubbleColumn).contentShape(.rect)
    }
}

private struct IslandGlyphStyle: ButtonStyle {
    @State private var isPointed = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label.foregroundStyle(isPointed ? Palette.Island.ink : Palette.Island.faint)
            .opacity(configuration.isPressed ? Opacity.pressed : 1).contentShape(.rect).onHover { isPointed = $0 }
    }
}

/// A round button beside the camera while it records.
public struct IslandDot: View {
    public enum Look { case cancel, finish, stop, open }
    private let look: Look
    private let act: () -> Void

    public init(_ look: Look, act: @escaping () -> Void) {
        self.look = look
        self.act = act
    }

    private var name: String {
        switch look {
        case .cancel: "Cancel"
        case .finish: "Finish and paste"
        case .stop: "Stop"
        case .open: "Open the note"
        }
    }

    @ViewBuilder private var glyph: some View {
        switch look {
        case .cancel: Image(systemName: "xmark")
        case .finish: Image(systemName: "checkmark")
        case .stop: RoundedRectangle(cornerRadius: Space.xxs).fill(Palette.Island.stop).frame(width: Metrics.Island.stop, height: Metrics.Island.stop)
        case .open: Image(systemName: "arrow.up.right")
        }
    }

    public var body: some View {
        Button(action: act) { glyph.font(Typeface.symbol(10, .bold)).frame(width: Metrics.Island.dot, height: Metrics.Island.dot) }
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
    var isQuiet = false
    let shape: Outline
    @State private var isPointed = false

    private var fill: Color {
        if isBright { return isPointed ? Palette.Island.ink : Palette.Island.bright }
        if isQuiet { return isPointed ? Palette.Island.bubbleLit : Palette.Island.bubble }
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

/// The yellow camera of a call that was noticed.
public struct CallMark: View {
    public init() {}
    public var body: some View { Image(systemName: "video.fill").font(Typeface.symbol(17)).foregroundStyle(Palette.Island.camera).accessibilityHidden(true) }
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
