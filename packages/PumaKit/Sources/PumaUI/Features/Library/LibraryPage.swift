import SwiftUI

/// The app's own window: Home, Notetaker, Insights, and Settings over them.
struct LibraryPage: View {
    let app: AppModel
    @Environment(\.colorScheme) private var scheme

    private var library: LibraryModel { app.library }

    var body: some View {
        ZStack {
            VStack(spacing: 0) {
                TitleBarButton(scheme == .dark ? "sun.max" : "moon", scheme == .dark ? "Light" : "Dark") {
                    app.preferences.theme = scheme == .dark ? .light : .dark
                }
                .zIndex(1)
                HStack(spacing: 0) {
                    sidebar.frame(width: Metrics.sidebar)
                    PageSwitch(library.page) { page }.frame(maxWidth: .infinity, maxHeight: .infinity).surface(.page, radius: Metrics.pageRadius).padding([.trailing, .bottom], Space.s)
                }
            }
            SheetLayer(isShown: library.settings != nil) { library.settings = nil } sheet: {
                SettingsLayer(app: app).padding(.horizontal, Metrics.bar).padding(.vertical, Space.xxl)
            }
            SheetLayer(isShown: library.settings != nil && app.keyboard.isShown) { app.keyboard.isShown = false } sheet: { ShortcutsLayer(app: app) }
        }
        .textStyle(.body).frame(minWidth: Metrics.libraryMinimum.width, minHeight: Metrics.libraryMinimum.height).pane(.side)
    }

    @ViewBuilder private var page: some View {
        switch library.page {
        case .home: HomePage(app: app)
        case .notetaker: NotetakerPage(app: app, library: library)
        case .insights: InsightsPage(app: app)
        }
    }

    private var sidebar: some View {
        SpreadColumn(alignment: .leading, spacing: Space.xs) {
            HStack(spacing: Space.s) {
                BrandMark()
                Title("Puma", .app)
            }
            .padding(.leading, Space.m).padding(.top, Space.s).padding(.bottom, Space.l)
            SelectionGroup(library.page) {
                SideRow("Home", symbol: "square.grid.2x2", isSelected: library.page == .home) { library.page = .home }
                SideRow("Notetaker", symbol: "record.circle", isSelected: library.page == .notetaker) { library.page = .notetaker }
                SideRow("Insights", symbol: "chart.bar", isSelected: library.page == .insights) { library.page = .insights }
            }
        } bottom: {
            Hairline().padding(.vertical, Space.s)
            SideRow("Settings", symbol: "gearshape") { library.settings = .general }
        }
        .padding(.horizontal, Space.s).padding(.bottom, Space.m)
    }
}
