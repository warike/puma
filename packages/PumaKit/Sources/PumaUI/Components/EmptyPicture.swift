import SwiftUI

/// What stands where nothing is yet, such as a search with no words: Puma's mark on a round tile, a title and a line
/// under it, in the middle of the room it has. VoiceOver reads the two lines as one.
public struct EmptyPicture: View {
    private let title: String
    private let words: String
    @ScaledMetric(relativeTo: .body) private var textScale: CGFloat = 1

    public init(_ title: String, words: String) {
        self.title = title
        self.words = words
    }

    /// The tile grows with the text, as far as a round button does.
    private var grown: CGFloat { min(textScale, Metrics.Dot.mostGrowth) }

    public var body: some View {
        VStack(spacing: Space.m) {
            BrandMark().scaleEffect(Metrics.Phone.tileSymbol / Metrics.brand * grown)
                .frame(width: Metrics.Phone.tile * grown, height: Metrics.Phone.tile * grown)
                .background(Palette.edge, in: .circle).accessibilityHidden(true)
            Text(title).textStyle(.strong).multilineTextAlignment(.center)
            Text(words).textStyle(.detail, .soft).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, Space.page).frame(maxWidth: Metrics.Phone.start).frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}
