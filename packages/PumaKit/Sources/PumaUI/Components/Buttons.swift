import SwiftUI

/// The filled buttons of the windows; `isMain`: the one that matters.
/// Turned off, it is grey.
public struct FilledButtonStyle: ButtonStyle {
    let isMain: Bool
    let height: CGFloat
    @Environment(\.isEnabled) private var isEnabled

    public func makeBody(configuration: Configuration) -> some View {
        let isStrong = isMain && isEnabled
        return configuration.label.labelStyle(EdgeLabelStyle()).font(Typeface.button)
            .foregroundStyle(isStrong ? Palette.onStrong : isEnabled ? Palette.ink : Palette.faint)
            .padding(.horizontal, Space.m).frame(height: height)
            .background(isStrong ? Palette.strong : Palette.edge, in: .rect(cornerRadius: Metrics.controlRadius))
            .pressed(configuration)
    }
}

/// A title and its icon, as a button shows them, with the icon measured by a walk.
private struct EdgeLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        Label { configuration.title } icon: { configuration.icon.edgeIcon("The icon of a button") }.labelStyle(.titleAndIcon)
    }
}

/// A round button on a bar: Stop, Resume.
public struct CapsuleButtonStyle: ButtonStyle {
    public func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(Typeface.strong).foregroundStyle(Palette.ink).padding(.horizontal, Space.l).frame(height: Metrics.bar)
            .background(Palette.card, in: .capsule).overlay(Capsule().strokeBorder(Palette.edge))
            .pressed(configuration)
    }
}

/// A whole row that can be clicked and lights up under the pointer.
public struct RowButtonStyle: ButtonStyle {
    let height: CGFloat?
    let isSelected: Bool

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label.padding(.horizontal, Space.m).frame(maxWidth: .infinity, minHeight: height, alignment: .leading)
            // The chosen row's ground is its own mark, so that it can slide to the next one; the pointer lights the others.
            .modifier(Highlight(radius: Metrics.rowRadius, lit: isSelected ? .clear : Palette.edge.opacity(Opacity.quiet), rest: .clear, onPoint: { _ in }))
            .background { if isSelected { SelectionMark(look: .ground) } }.pressed(configuration)
    }
}

/// Words that can be clicked; grey while they cannot.
public struct WordButtonStyle: ButtonStyle {
    let isUnderlined: Bool
    @Environment(\.isEnabled) private var isEnabled

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label.underline(isUnderlined && isEnabled).opacity(isEnabled ? 1 : Opacity.quiet).contentShape(.rect).pressed(configuration)
    }
}

extension View {
    fileprivate func pressed(_ configuration: ButtonStyleConfiguration) -> some View { opacity(configuration.isPressed ? Opacity.pressed : 1).contentShape(.rect) }
}

extension ButtonStyle where Self == FilledButtonStyle {
    public static func filled(isMain: Bool = false, height: CGFloat = Metrics.control) -> Self { Self(isMain: isMain, height: height) }
}

extension ButtonStyle where Self == CapsuleButtonStyle {
    public static func capsule() -> Self { Self() }
}

extension ButtonStyle where Self == RowButtonStyle {
    public static func row(height: CGFloat? = nil, isSelected: Bool = false) -> Self { Self(height: height, isSelected: isSelected) }
}

extension ButtonStyle where Self == WordButtonStyle {
    public static func words(isUnderlined: Bool = false) -> Self { Self(isUnderlined: isUnderlined) }
}

/// A small glyph that lights up and names itself under the pointer; grey, and unlit, while it is turned off.
public struct IconButton: View {
    private let symbol: String
    private let name: String
    private let isTipBelow: Bool
    private let edge: HorizontalAlignment
    private let isFilled: Bool
    private let size: CGFloat
    private let act: () -> Void
    @Environment(\.isEnabled) private var isEnabled

    public init(_ symbol: String, _ name: String, isTipBelow: Bool = false, edge: HorizontalAlignment = .center, isFilled: Bool = false, act: @escaping () -> Void) {
        self.init(symbol, name, isTipBelow: isTipBelow, edge: edge, isFilled: isFilled, size: isFilled ? Metrics.control : Metrics.iconButton, act: act)
    }

    init(_ symbol: String, _ name: String, isTipBelow: Bool, edge: HorizontalAlignment, isFilled: Bool = false, size: CGFloat, act: @escaping () -> Void) {
        self.symbol = symbol
        self.name = name
        self.isTipBelow = isTipBelow
        self.edge = edge
        self.isFilled = isFilled
        self.size = size
        self.act = act
    }

    public var body: some View {
        Button(action: act) {
            Image(systemName: symbol).font(Typeface.symbol(13)).foregroundStyle(!isEnabled ? Palette.faint : isFilled ? Palette.ink : Palette.soft)
                .frame(width: size, height: size).edgeIcon(name, radius: Metrics.controlRadius).hoverHighlight(isSelected: isFilled)
        }
        .buttonStyle(.plain).tip(name, isBelow: isTipBelow, edge: edge)
    }
}

/// The button in the corner of a window's title bar, in line with the window's own three: as far in, and on their middle.
public struct TitleBarButton: View {
    private let symbol: String
    private let name: String
    private let act: () -> Void

    public init(_ symbol: String, _ name: String, act: @escaping () -> Void) {
        self.symbol = symbol
        self.name = name
        self.act = act
    }

    public var body: some View {
        IconButton(symbol, name, isTipBelow: true, edge: .trailing, size: Metrics.titleBarButton, act: act)
            .padding(.top, Metrics.windowButtonsMiddle - Metrics.titleBarButton / 2).padding(.trailing, Metrics.windowButtonsInset)
            .frame(maxWidth: .infinity, maxHeight: Metrics.titleBar, alignment: .topTrailing)
    }
}

/// A round glyph button that floats over a page. Turned off, the main one is grey. On the Mac it stands on the page's
/// own colours; on the iPhone and the iPad in the system's glass, at least as big as a finger, growing with the text size.
public struct RoundButton: View {
    /// What it shows: a glyph, the red dot of record, or Puma's mark.
    public enum Face: Equatable { case symbol(String), record, mark }
    /// The one that matters is `main`: black on light, white on dark. `dark` is black on both, as the record button.
    public enum Tone: Sendable { case plain, main, dark }
    private let face: Face
    private let name: String
    private let tone: Tone
    private let size: Metrics.Dot
    private let act: () -> Void
    @Environment(\.isEnabled) private var isEnabled
    @ScaledMetric(relativeTo: .body) private var textScale: CGFloat = 1

    public init(_ symbol: String, _ name: String, isMain: Bool = false, act: @escaping () -> Void) {
        self.init(.symbol(symbol), name, tone: isMain ? .main : .plain, size: isMain ? .main : .floating, act: act)
    }

    public init(_ face: Face, _ name: String, tone: Tone = .plain, size: Metrics.Dot, act: @escaping () -> Void) {
        self.face = face
        self.name = name
        self.tone = tone
        self.size = size
        self.act = act
    }

    /// The Mac's text has one size.
    private var scale: CGFloat {
        #if os(macOS)
        1
        #else
        min(textScale, Metrics.Dot.mostGrowth)
        #endif
    }

    @ViewBuilder private func glyph(_ ink: Color) -> some View {
        switch face {
        case .symbol(let symbol):
            // lint:allow edge-icon measured on the circle below, whose fill is the light behind the glyph
            Image(systemName: symbol).font(Typeface.symbol(size.glyph * scale, size.weight))
        case .record: Circle().fill(Palette.Island.stop).frame(width: size.mark * scale, height: size.mark * scale)
        case .mark: BrandMark(ink: ink).scaleEffect(scale)
        }
    }

    #if os(macOS)
    public var body: some View {
        Button(action: act) { circle.contentShape(.circle) }.buttonStyle(.plain).tip(name, edge: .trailing)
    }

    private var circle: some View {
        let isStrong = tone != .plain && isEnabled, ink = isStrong ? Palette.onStrong : isEnabled ? Palette.ink : Palette.faint
        return glyph(ink).foregroundStyle(ink)
            .frame(width: size.circle, height: size.circle).edgeIcon(name)
            .background(isStrong ? Palette.strong : tone != .plain ? Palette.edge : Palette.card, in: .circle)
            .overlay(Circle().strokeBorder(tone != .plain ? .clear : Palette.edge)).castShadow(tone != .plain ? .none : .bar)
    }
    #else
    var tint: GlassTint {
        switch tone {
        case .plain: .clear
        case .main: .strong
        case .dark: .dark
        }
    }

    public var body: some View {
        Button(action: act) { circle.contentShape(.circle) }.buttonStyle(RoundPress()).tip(name, edge: .trailing)
    }

    private var circle: some View {
        let ink = isEnabled ? tint.ink : Palette.faint
        return glyph(ink).foregroundStyle(ink).frame(width: size.circle * scale, height: size.circle * scale).edgeIcon(name)
            .surface(.glass(isEnabled ? tint.live : .clear), in: Circle()).frame(width: Self.side(size, scale: scale), height: Self.side(size, scale: scale))
    }

    /// The room the button takes: its circle at the text's scale, never less than a finger.
    static func side(_ size: Metrics.Dot, scale: CGFloat) -> CGFloat { max(size.circle * scale, Metrics.touch) }
    #endif
}

#if !os(macOS)
/// A round button on the iPhone dims while it is held; its glass answers the touch too, while motion is welcome.
private struct RoundPress: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View { configuration.label.opacity(configuration.isPressed ? Opacity.pressed : 1) }
}
#endif

/// The three dots, and what else can be done.
public struct MoreMenu<Items: View>: View {
    private let items: Items
    public init(@ViewBuilder items: () -> Items) { self.items = items() }

    public var body: some View {
        // lint:allow edge-icon AppKit draws the label of a menu, so the menu around it is measured
        OpenableMenu(title: "More") { items } label: { Image(systemName: "ellipsis").font(Typeface.symbol(14, .semibold)) }
            #if os(macOS)
            .menuStyle(.borderlessButton)
            #endif
            .menuIndicator(.hidden).frame(width: Metrics.control, height: Metrics.control).edgeIcon("More")
    }
}

/// One line of a `MoreMenu`: what can be done with a note, with its sign, the same wherever the note stands.
public struct MenuItem: View {
    public enum Kind {
        case open, copyTranscript, copySummary, moveToTrash

        var name: String {
            switch self {
            case .open: "Open"
            case .copyTranscript: "Copy transcript"
            case .copySummary: "Copy summary"
            case .moveToTrash: "Move to Trash"
            }
        }

        var symbol: String {
            switch self {
            case .open: "arrow.up.forward.square"
            case .copyTranscript: "doc.on.doc"
            case .copySummary: "text.quote"
            case .moveToTrash: "trash"
            }
        }

        var role: ButtonRole? { self == .moveToTrash ? .destructive : nil }
    }

    private let kind: Kind
    private let act: () -> Void
    @Environment(\.isEnabled) private var isEnabled

    public init(_ kind: Kind, act: @escaping () -> Void) {
        self.kind = kind
        self.act = act
    }

    public var body: some View {
        Button(role: kind.role, action: act) {
            // lint:allow edge-icon AppKit draws the lines of a menu, and their signs
            Label { name } icon: { Image(systemName: kind.symbol) }
        }
    }

    /// macOS draws the line in the colour of its title, and leaves `role` to VoiceOver: what destroys gets the alarm, while it can be chosen.
    @ViewBuilder private var name: some View {
        if kind.role == .destructive, isEnabled { Text(kind.name).foregroundStyle(Palette.alarm) } else { Text(kind.name) }
    }
}
