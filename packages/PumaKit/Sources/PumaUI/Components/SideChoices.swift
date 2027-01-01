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
/// pointer and travels to the next one; everything shuts at once.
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
        .animation(Motion.slide(isStill: isStill), value: pointed)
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
    @Environment(\.showsAllTips) private var showsAll
    @Environment(\.accessibilityReduceMotion) private var isStill

    var body: some View {
        ZStack(alignment: .topLeading) { names }.animation(Motion.slide(isStill: isStill), value: pointed)
    }

    @ViewBuilder private var names: some View {
        if showsAll { ForEach(Array(choices.enumerated()), id: \.element.id) { place, choice in name(choice, at: place) } }
        else if let pointed, choices.indices.contains(pointed) { name(choices[pointed], at: pointed).arrives(.behind) }
    }

    /// Centred on the middle of its button.
    private func name(_ choice: SideChoice, at place: Int) -> some View {
        SideName(choice.name).frame(height: 0).offset(y: SideChoices.middle(of: place, heights: choices.map(\.height)))
    }
}

