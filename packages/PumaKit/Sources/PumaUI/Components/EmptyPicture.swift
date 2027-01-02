import SwiftUI

/// What stands where nothing is yet, such as a search with no words: Puma's mark on a round tile, a title and a line
/// under it, in the middle of the room it has. VoiceOver reads the two lines as one.
public struct EmptyPicture: View {
    private let title: String
    private let words: String

    public init(_ title: String, words: String) {
        self.title = title
        self.words = words
    }

    public var body: some View {
        VStack(spacing: Space.m) {
            RoundTile(.mark, name: title)
            Text(title).textStyle(.strong).multilineTextAlignment(.center).accessibilityAddTraits(.isHeader)
            Text(words).textStyle(.detail, .soft).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, Space.page).frame(maxWidth: Metrics.Phone.start).frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}
