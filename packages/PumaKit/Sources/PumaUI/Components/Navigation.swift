import SwiftUI

/// The tabs at the foot of the iPhone, and at the top of the iPad: one page for each, the chosen one shown. A page can hide
/// the bar while it is open, with `tabBarHidden()`. The Mac's window has its column at the side instead.
public struct PageTabs<Value: Hashable, Page: View>: View {
    /// One tab: the page it shows, its name and its glyph.
    public struct Item: Identifiable {
        public let id: Value
        let name: String
        let symbol: String

        public init(_ id: Value, _ name: String, symbol: String) {
            self.id = id
            self.name = name
            self.symbol = symbol
        }
    }

    private let items: [Item]
    private let page: (Value) -> Page
    @Binding private var selection: Value

    public init(selection: Binding<Value>, items: [Item], @ViewBuilder page: @escaping (Value) -> Page) {
        _selection = selection
        self.items = items
        self.page = page
    }

    public var body: some View {
        TabView(selection: $selection) {
            ForEach(items) { item in
                // lint:allow edge-icon the system draws the tab bar, and the glyphs on it
                Tab(item.name, systemImage: item.symbol, value: item.id) { page(item.id) }
            }
        }
    }
}

/// Whether a bar of the system shows: as the system decides, or hidden.
enum Bars {
    static func visibility(isHidden: Bool) -> Visibility { isHidden ? .hidden : .automatic }
}

extension View {
    /// A page that shows its own header: no bar over it, and its navigation title names the way back to it. `isHidden`
    /// false keeps the bar, where the system's own search field stands in it, as on the iPad.
    @ViewBuilder public func barHidden(_ isHidden: Bool = true) -> some View {
        #if os(iOS)
        toolbar(Bars.visibility(isHidden: isHidden), for: .navigationBar)
        #else
        self
        #endif
    }

    /// The three dots of a page in its bar, at the end, as the iPhone's and the iPad's pages have them. The Mac's test host
    /// has no bar, so there they stand in the page's corner.
    @ViewBuilder public func barMenu<Items: View>(@ViewBuilder _ items: () -> Items) -> some View {
        #if os(iOS)
        toolbar { ToolbarItem(placement: .primaryAction) { MoreMenu(items: items) } }
        #else
        overlay(alignment: .topTrailing) { MoreMenu(items: items) }
        #endif
    }

    /// The bar of a sheet on the iPhone and the iPad: its title small in the middle, and the system's round cross that
    /// closes it at the end. The Mac's sheets draw their own header.
    @ViewBuilder public func sheetBar(_ title: String, close: @escaping () -> Void) -> some View {
        #if os(iOS)
        navigationTitle(title).navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    // lint:allow edge-icon the system draws the bar's round buttons, and the glyphs on them
                    Button("Close", systemImage: "xmark", role: .close, action: close)
                }
            }
        #else
        self
        #endif
    }

    /// A page that takes the whole screen while it is open, as a note being read: the tabs at the foot go away, and come
    /// back with the page under it. The Mac has no tab bar.
    @ViewBuilder public func tabBarHidden(_ isHidden: Bool = true) -> some View {
        #if os(iOS)
        toolbarVisibility(Bars.visibility(isHidden: isHidden), for: .tabBar)
        #else
        self
        #endif
    }
}

/// The iPad's two columns: the list at the side, and what is chosen in it beside it. On the iPhone the system shows one
/// at a time, the list first. The Mac's window lays out its own column at the side.
public struct SplitPages<Side: View, Detail: View>: View {
    private let side: Side
    private let detail: Detail

    public init(@ViewBuilder side: () -> Side, @ViewBuilder detail: () -> Detail) {
        self.side = side()
        self.detail = detail()
    }

    public var body: some View {
        NavigationSplitView { side.navigationSplitViewColumnWidth(Metrics.Phone.splitSide) } detail: { detail }
    }
}

/// Which page of a few the person is on, as dots under the pages: the current one dark. It is no control; VoiceOver reads
/// "Page 2 of 4". The dark dot moves softly, or at once with Reduce Motion on.
public struct PageDots: View {
    struct Dot: Identifiable, Equatable {
        let id: Int
        let isCurrent: Bool
    }

    private let page: Int
    private let pages: Int
    @Environment(\.accessibilityReduceMotion) private var isStill

    /// `page`: counted from 1.
    public init(page: Int, of pages: Int) {
        self.page = page
        self.pages = pages
    }

    /// A dot for each page; the current one, kept within the pages, is dark.
    static func dots(page: Int, of pages: Int) -> [Dot] {
        let current = min(max(page, 1), pages)
        return (0..<max(pages, 0)).map { Dot(id: $0 + 1, isCurrent: $0 + 1 == current) }
    }

    public var body: some View {
        HStack(spacing: Space.s) {
            ForEach(Self.dots(page: page, of: pages)) { dot in
                Circle().fill(dot.isCurrent ? Palette.ink : Palette.faint).frame(width: Metrics.dot, height: Metrics.dot)
            }
        }
        .animation(Motion.fade(isStill: isStill), value: page)
        .accessibilityElement(children: .ignore).accessibilityLabel("Page \(min(max(page, 1), pages)) of \(pages)")
    }
}
