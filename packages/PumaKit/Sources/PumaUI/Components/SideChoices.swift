import SwiftUI

/// One thing the pill offers: its symbol, its name, and the key that does it too.
public struct SideChoice: Identifiable {
    public var id: String { symbol }
    let symbol: String
    let name: Text
    let height: CGFloat
    let act: () -> Void

    public init(_ symbol: String, _ name: LocalizedStringKey, key: String? = nil, height: CGFloat = Metrics.Side.width, act: @escaping () -> Void) {
        self.symbol = symbol
        self.name = key.map { .named(name, key: $0) } ?? Text(name)
        self.height = height
        self.act = act
    }
}

/// The thin mark, which grows into its buttons when the pointer comes. One name stands beside the button under the
/// pointer and travels to the next one, words and label as one; everything shuts at once.
public struct SideChoices: View {
    private let isOpen: Bool
    private let choices: [SideChoice]
    @Environment(\.accessibilityReduceMotion) private var isStill
    @State private var pointed: Int?

    public init(isOpen: Bool, _ choices: [SideChoice]) {
        self.isOpen = isOpen
        self.choices = choices
    }

    public var body: some View {
        ZStack {
            VStack(spacing: Metrics.Side.gap) {
                if isOpen {
                    ForEach(Array(choices.enumerated()), id: \.element.id) { place, choice in
                        SideKey(choice: choice, isLit: pointed == place).onHover { if $0 { pointed = place } }.arrives(.grow(place: place))
                    }
                }
            }
            // The gaps too, so that the name does not blink on its way to the next button.
            .contentShape(.rect).onHover { if !$0 { pointed = nil } }
            .background(alignment: .topLeading) { if isOpen { SideChoiceNames(choices: choices, pointed: pointed) } }
            if !isOpen { SideMark().arrives(.swell) }
        }
        .animation(Motion.step(isStill: isStill), value: pointed)
        .onChange(of: isOpen) { if !isOpen { pointed = nil } }
    }

    /// From the top of the first button to the middle of this one.
    static func middle(of place: Int, heights: [CGFloat]) -> CGFloat {
        heights.prefix(place).reduce(0, +) + CGFloat(place) * Metrics.Side.gap + heights[place] / 2
    }
}

/// The name beside the button under the pointer, or every name for a picture of them all.
struct SideChoiceNames: View {
    let choices: [SideChoice]
    let pointed: Int?
    /// How it travels to the next button: `Motion.step`, or in a test a clock the test turns itself.
    var moves: (_ isStill: Bool) -> Animation? = Motion.step(isStill:)
    @Environment(\.showsAllTips) private var showsAll
    @Environment(\.accessibilityReduceMotion) private var isStill

    var body: some View {
        ZStack(alignment: .topLeading) { names }.animation(moves(isStill), value: pointed)
    }

    @ViewBuilder private var names: some View {
        if showsAll { ForEach(Array(choices.enumerated()), id: \.element.id) { place, choice in name(choice, at: place) } }
        else if let pointed, choices.indices.contains(pointed) { name(choices[pointed], at: pointed).arrives(.behind) }
    }

    /// Centred on the middle of its button. For another button its words and the width of its label change at once, so
    /// that the label is always as wide as its words and no words are ever out of it; only where it stands travels, in
    /// `Motion.hop`. The first name still comes out from behind its button.
    private func name(_ choice: SideChoice, at place: Int) -> some View {
        SideName(choice.name).transaction(value: place) { $0.animation = nil }.frame(height: 0)
            .modifier(Drop(y: SideChoices.middle(of: place, heights: choices.map(\.height))))
    }
}

/// Down by `y`, moved frame by frame here: the offset of a view whose own changes are not animated would jump.
private struct Drop: GeometryEffect {
    var y: CGFloat

    var animatableData: CGFloat {
        get { y }
        set { y = newValue }
    }

    func effectValue(size: CGSize) -> ProjectionTransform { ProjectionTransform(CGAffineTransform(translationX: 0, y: y)) }
}
