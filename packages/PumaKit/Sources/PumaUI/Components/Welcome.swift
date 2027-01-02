import SwiftUI

/// One step of the first start on the iPhone and the iPad: a glyph on a round tile, a title, a few words, a picture, the
/// one wide button, the dots of the steps under it, and Skip in the corner while there is something to skip. What does not
/// fit a large text size scrolls.
public struct WelcomeStep<Picture: View>: View {
    private let symbol: String
    private let title: String
    private let words: String
    private let button: String
    private let page: Int
    private let pages: Int
    private let go: () -> Void
    private let skip: (() -> Void)?
    private let picture: Picture

    /// `page`: this step, counted from 1. `skip`: none on the last step.
    public init(symbol: String, title: String, words: String, button: String, page: Int, of pages: Int, go: @escaping () -> Void,
                skip: (() -> Void)? = nil, @ViewBuilder picture: () -> Picture) {
        self.symbol = symbol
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
            ViewThatFits(in: .vertical) {
                middle.frame(maxHeight: .infinity)
                ScrollView { middle.padding(.vertical, Space.xl) }
            }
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
            Image(systemName: symbol).font(Typeface.symbol(Metrics.Phone.tileSymbol, .regular)).foregroundStyle(Palette.ink)
                .frame(width: Metrics.Phone.tile, height: Metrics.Phone.tile).edgeIcon(title).background(Palette.edge, in: .circle).accessibilityHidden(true)
            Title(title, .sheet).multilineTextAlignment(.center).accessibilityAddTraits(.isHeader)
            Text(words).textStyle(.reading, .soft).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            picture
        }
        .padding(.horizontal, Space.page).frame(maxWidth: Metrics.Phone.start)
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

    /// It is a picture: it takes no touch.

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
