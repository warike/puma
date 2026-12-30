import SwiftUI

extension AnyTransition {
    /// The pill and what is beside it come and go as they are.
    @MainActor public static var fade: AnyTransition { .opacity }
}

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
        content.background(isLit ? Palette.Island.line : Palette.Island.fill, in: shape)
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
    private let symbol: String
    private let name: Text
    private let height: CGFloat
    private let act: () -> Void
    @Environment(\.showsAllTips) private var showsAll
    @State private var isPointed = false

    public init(_ symbol: String, _ name: LocalizedStringKey, key: String? = nil, height: CGFloat = Metrics.Side.width, act: @escaping () -> Void) {
        self.symbol = symbol
        self.name = key.map { .named(name, key: $0) } ?? Text(name)
        self.height = height
        self.act = act
    }

    public var body: some View {
        Button(action: act) {
            Image(systemName: symbol).font(Typeface.symbol(14)).foregroundStyle(Palette.Island.ink).frame(width: Metrics.Side.width, height: height)
                .modifier(SideFill(radius: Metrics.Side.radius, isLit: isPointed)).contentShape(.rect(cornerRadius: Metrics.Side.radius))
        }
        .buttonStyle(.plain).onHover { isPointed = $0 }.accessibilityLabel(name)
        .overlay(alignment: .leading) {
            if isPointed || showsAll {
                HStack(spacing: Metrics.Side.gap) {
                    Color.clear.frame(width: Metrics.Side.width)
                    SideLabel(name)
                }
                .fixedSize().allowsHitTesting(false)
            }
        }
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
        VStack(spacing: Space.s) { content }.frame(width: Metrics.Side.width, height: height).modifier(SideFill(radius: Metrics.Side.radius))
    }
}

/// The black label beside the pill: a name, a hint, or the words as they are heard.
public struct SideLabel: View {
    private let text: Text

    public init(_ text: LocalizedStringKey) { self.text = Text(text) }
    public init(_ text: Text) { self.text = text }
    public init(words: String) { text = Text(verbatim: words) }

    public var body: some View {
        text.font(Typeface.body).foregroundStyle(Palette.Island.ink).padding(.horizontal, Space.l).padding(.vertical, Metrics.Side.labelInset)
            .frame(minHeight: Metrics.Side.label).modifier(SideFill(radius: Metrics.Side.label / 2)).frame(maxWidth: Metrics.Side.words, alignment: .leading)
            .fixedSize(horizontal: false, vertical: true).environment(\.layoutDirection, .leftToRight)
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
