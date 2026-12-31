import SwiftUI

/// A card of one number: its name, and `aside` at the other end of that line, over what it holds. A drawing, when
/// there is one, stands in its corner at the foot.
public struct StatCard<Content: View, Drawing: View>: View {
    private let title: String
    private let aside: String?
    private let isGreen: Bool
    private let content: Content
    private let drawing: Drawing

    public init(_ title: String, aside: String? = nil, isGreen: Bool = false, @ViewBuilder content: () -> Content,
                @ViewBuilder drawing: () -> Drawing = { EmptyView() }) {
        self.title = title
        self.aside = aside
        self.isGreen = isGreen
        self.content = content()
        self.drawing = drawing()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: Space.xs) {
            HStack(alignment: .firstTextBaseline) {
                Text(title).textStyle(.strong, isGreen ? .onGreen : .ink)
                Spacer(minLength: Space.s)
                if let aside { Text(aside).textStyle(.body, isGreen ? .onGreenSoft : .soft) }
            }
            content
            Spacer(minLength: 0)
            HStack {
                Spacer(minLength: 0)
                drawing
            }
        }
        .padding(Space.l).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).surface(isGreen ? .green : .card)
        .accessibilityElement(children: .combine)
    }
}

/// Four cards in three columns: a tall one, two over each other, and a tall one; every column as tall as the tallest.
public struct StatGrid<Tall: View, Top: View, Bottom: View, Side: View>: View {
    private let tall: Tall
    private let top: Top
    private let bottom: Bottom
    private let side: Side

    public init(@ViewBuilder tall: () -> Tall, @ViewBuilder top: () -> Top, @ViewBuilder bottom: () -> Bottom, @ViewBuilder side: () -> Side) {
        self.tall = tall()
        self.top = top()
        self.bottom = bottom()
        self.side = side()
    }

    public var body: some View {
        HStack(alignment: .top, spacing: Space.m) {
            tall
            VStack(spacing: Space.m) {
                top
                bottom
            }
            side
        }
        .fixedSize(horizontal: false, vertical: true)
    }
}
