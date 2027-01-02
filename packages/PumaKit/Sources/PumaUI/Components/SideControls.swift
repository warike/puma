import SwiftUI

extension View {
    /// The pill eases into its new form when `value` changes.
    public func eases(with value: some Equatable) -> some View { animation(.easeOut(duration: Motion.appear), value: value) }
}

/// The black, outlined shape of everything at the side of the screen.
private struct SideFill: ViewModifier {
    let radius: CGFloat
    var isLit = false

    func body(content: Content) -> some View {
        // Circular: a continuous corner as round as its side is long leaves nicks in the line.
        let shape = RoundedRectangle(cornerRadius: radius, style: .circular)
        content.edgeShape(shape).background(isLit ? Palette.Island.line : Palette.Island.fill, in: shape)
            .overlay(shape.strokeBorder(isLit ? Palette.Island.lineLit : Palette.Island.line))
    }
}

/// The thin outline that waits for the pointer.
public struct SideMark: View {
    public init() {}

    public var body: some View {
        Color.clear.frame(width: Metrics.Side.rest.width, height: Metrics.Side.rest.height).background(Palette.Island.fill, in: .capsule)
            .overlay(Capsule().strokeBorder(Palette.Island.faint)).accessibilityLabel("Puma")
    }
}

/// A button of the pill, with its name beside it while the pointer is on it, and its key in bold after the name.
public struct SideButton: View {
    private let choice: SideChoice
    @Environment(\.showsAllTips) private var showsAll
    @State private var isPointed = false

    public init(_ symbol: String, _ name: LocalizedStringKey, key: String? = nil, height: CGFloat = Metrics.Side.width, act: @escaping () -> Void) {
        choice = SideChoice(symbol, name, key: key, height: height, act: act)
    }

    public var body: some View {
        SideKey(choice: choice, isLit: isPointed).onHover { isPointed = $0 }
            .background(alignment: .leading) { if isPointed || showsAll { SideName(choice.name).arrives(.behind) } }
    }
}

/// The round button itself.
struct SideKey: View {
    let choice: SideChoice
    let isLit: Bool

    var body: some View {
        Button(action: choice.act) {
            Image(systemName: choice.symbol).font(Typeface.symbol(Metrics.Side.glyph)).edgeIcon(choice.symbol).foregroundStyle(Palette.Island.ink).frame(width: Metrics.Side.width, height: choice.height)
                .modifier(SideFill(radius: Metrics.Side.radius, isLit: isLit)).contentShape(.rect(cornerRadius: Metrics.Side.radius))
        }
        .buttonStyle(.plain).accessibilityLabel(choice.name)
    }
}

/// The name beside a button, behind it so that it can come out from under it.
struct SideName: View {
    let name: Text

    init(_ name: Text) { self.name = name }

    var body: some View {
        HStack(spacing: Metrics.Side.gap) {
            Color.clear.frame(width: Metrics.Side.width)
            SideLabel(name)
        }
        .fixedSize().allowsHitTesting(false)
    }
}

/// The capsule while something is recorded.
public struct SideCapsule<Content: View>: View {
    private let height: CGFloat
    private let content: Content

    public init(height: CGFloat, @ViewBuilder content: () -> Content) {
        self.height = height
        self.content = content()
    }

    public var body: some View {
        VStack(spacing: Space.s) { content }.padding(.vertical, Space.edge).frame(width: Metrics.Side.width, height: height)
            .modifier(SideFill(radius: Metrics.Side.radius))
    }
}

/// The black label beside the pill: a name, a hint, or the words as they are heard. Its words read left to right, and it
/// stands against the pill on either side.
public struct SideLabel<Words: View>: View {
    private let text: Words

    public init(_ text: LocalizedStringKey) where Words == Text { self.text = Text(text) }
    public init(_ text: Text) where Words == Text { self.text = text }
    /// The words as they are heard: `LiveWords`, in the label's own type.
    public init(words: String) where Words == LiveWords { text = LiveWords(words, in: .side) }

    public var body: some View {
        text.font(Typeface.body).foregroundStyle(Palette.Island.ink).padding(.horizontal, Space.l).padding(.vertical, Metrics.Side.labelInset)
            .frame(minHeight: Metrics.Side.label).modifier(SideFill(radius: Metrics.Side.label / 2)).environment(\.layoutDirection, .leftToRight)
            .frame(maxWidth: Metrics.Side.words, alignment: .leading).fixedSize(horizontal: false, vertical: true)
    }
}

/// A card at the side: a question, an offer, or what is being said.
public struct SideCard<Content: View>: View {
    private let size: CGSize
    private let content: Content

    public init(size: CGSize, @ViewBuilder content: () -> Content) {
        self.size = size
        self.content = content()
    }

    public var body: some View {
        content.frame(width: size.width, height: size.height).clipShape(.rect(cornerRadius: Metrics.pageRadius))
            .modifier(SideFill(radius: Metrics.pageRadius)).environment(\.layoutDirection, .leftToRight)
    }
}
