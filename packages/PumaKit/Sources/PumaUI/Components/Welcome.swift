import SwiftUI

/// One step of the first start on the iPhone and the iPad: a glyph on a round tile, a title, a few words, a picture, the
/// one wide button, the dots of the steps under it, and Skip in the corner while there is something to skip. What does not
/// fit a large text size scrolls; what fits stands in the middle. It is one view either way, so a field in the picture
/// keeps the keyboard when the room changes.
public struct WelcomeStep<Picture: View>: View {
    /// What the round tile shows: a glyph, or Puma's mark.
    public typealias Tile = RoundTile.Glyph

    private let tile: Tile
    private let title: String
    private let words: String
    private let button: String
    private let page: Int
    private let pages: Int
    private let go: () -> Void
    private let skip: (() -> Void)?
    private let picture: Picture
    /// The height of the room the step has, so what fits stands in its middle.
    @State private var room: CGFloat = 0

    /// `page`: this step, counted from 1. `skip`: none on the last step.
    public init(symbol: String, title: String, words: String, button: String, page: Int, of pages: Int, go: @escaping () -> Void,
                skip: (() -> Void)? = nil, @ViewBuilder picture: () -> Picture) {
        self.init(tile: .symbol(symbol), title: title, words: words, button: button, page: page, of: pages, go: go, skip: skip, picture: picture)
    }

    public init(tile: Tile, title: String, words: String, button: String, page: Int, of pages: Int, go: @escaping () -> Void,
                skip: (() -> Void)? = nil, @ViewBuilder picture: () -> Picture) {
        self.tile = tile
        self.title = title
        self.words = words
        self.button = button
        self.page = page
        self.pages = pages
        self.go = go
        self.skip = skip
        self.picture = picture()
    }

    public var body: some View {
        VStack(spacing: Space.xl) {
            ScrollView {
                middle.padding(.vertical, Space.xl).frame(maxWidth: .infinity, minHeight: room)
            }
            .scrollBounceBehavior(.basedOnSize)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { room = $0 }
            VStack(spacing: Space.l) {
                // The main filled button, as wide as the words above it.
                Button(action: go) { Text(button).frame(maxWidth: Metrics.Phone.start) }.buttonStyle(.filled(isMain: true, height: Metrics.bar))
                    .padding(.horizontal, Space.page)
                PageDots(page: page, of: pages)
            }
        }
        .padding(.bottom, Space.l)
        .overlay(alignment: .topTrailing) {
            if let skip {
                Button("Skip", action: skip).buttonStyle(.capsule()).padding(.trailing, Space.l)
            }
        }
    }

    private var middle: some View {
        VStack(spacing: Space.l) {
            RoundTile(tile, name: title)
            Title(title, .sheet).multilineTextAlignment(.center).accessibilityAddTraits(.isHeader)
            Text(words).textStyle(.reading, .soft).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            picture
        }
        .padding(.horizontal, Space.page).frame(maxWidth: Metrics.Phone.start)
    }

}

/// A glyph, or Puma's mark, on a round tile: what heads a welcome step, and what stands where nothing is yet, as a
/// search with no words. VoiceOver skips it: the title under it says the same.
public struct RoundTile: View {
    public enum Glyph: Equatable { case symbol(String), mark }

    private let glyph: Glyph
    private let name: String

    /// `name`: what the glyph stands for, the title under it.
    public init(_ glyph: Glyph, name: String) {
        self.glyph = glyph
        self.name = name
    }

    public var body: some View {
        drawn.frame(width: Metrics.Phone.tile, height: Metrics.Phone.tile).background(Palette.edge, in: .circle).accessibilityHidden(true)
    }

    @ViewBuilder private var drawn: some View {
        switch glyph {
        case .symbol(let symbol):
            Image(systemName: symbol).font(Typeface.symbol(Metrics.Phone.tileSymbol, .regular)).foregroundStyle(Palette.ink).edgeIcon(name)
        case .mark: BrandMark().scaleEffect(Metrics.Phone.tileSymbol / Metrics.brand)
        }
    }
}

extension WelcomeStep where Picture == EmptyView {
    /// A step with no picture.
    public init(symbol: String, title: String, words: String, button: String, page: Int, of pages: Int, go: @escaping () -> Void, skip: (() -> Void)? = nil) {
        self.init(symbol: symbol, title: title, words: words, button: button, page: page, of: pages, go: go, skip: skip) { EmptyView() }
    }
}

/// A picture of the system's own Settings with a switch turned on, to show where to go: the Puma keyboard on, or Allow
/// Full Access on. Drawn with Puma's own row and switch, in the system's green; a finger cannot turn it off, and VoiceOver
/// reads what it shows instead of its parts.
public struct SwitchPicture: View {
    private let place: String
    private let title: String

    /// `place`: the heading over the switch in the system's Settings, as "Keyboards". `title`: the switch's name.
    public init(place: String, title: String) {
        self.place = place
        self.title = title
    }

    /// What VoiceOver reads in its place.
    var spoken: String { "Picture of Settings: under \(place), \(title) is on" }

    public var body: some View {
        VStack(alignment: .leading, spacing: Space.xs) {
            SectionHeader(place).padding(.leading, Space.l)
            SettingsCard { SettingRow(title, isLast: true) { SettingSwitch(title, isOn: .constant(true), tint: Palette.systemSwitch) } }
        }
        .allowsHitTesting(false)
        .accessibilityElement(children: .ignore).accessibilityLabel(spoken).accessibilityAddTraits(.isImage)
    }
}
