import SwiftUI

/// The app's own window: Home, Notetaker, and Settings over them.
struct LibraryPage: View {
    let app: AppModel
    @Environment(\.colorScheme) private var scheme

    private var library: LibraryModel { app.library }

    var body: some View {
        ZStack {
            VStack(spacing: 0) {
                HStack {
                    Spacer()
                    IconButton(scheme == .dark ? "sun.max" : "moon", scheme == .dark ? "Light" : "Dark", isTipBelow: true, edge: .trailing) {
                        app.preferences.theme = scheme == .dark ? .light : .dark
                    }
                }
                .padding(.horizontal, Space.m).frame(height: Metrics.titleBar).zIndex(1)
                HStack(spacing: 0) {
                    sidebar.frame(width: Metrics.sidebar)
                    page.frame(maxWidth: .infinity, maxHeight: .infinity).surface(.page, radius: Metrics.pageRadius).padding([.trailing, .bottom], Space.s)
                }
            }
            if library.settings != nil {
                Scrim { library.settings = nil }
                SettingsLayer(app: app).padding(.horizontal, Metrics.bar).padding(.vertical, Space.xxl)
            }
        }
        .textStyle(.body).frame(minWidth: Metrics.libraryMinimum.width, minHeight: Metrics.libraryMinimum.height).pane(.side)
    }

    @ViewBuilder private var page: some View {
        switch library.page {
        case .home: HomePage(app: app)
        case .notetaker: NotetakerPage(app: app, library: library)
        }
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: Space.xs) {
            HStack(spacing: Space.s) {
                BrandMark()
                Text("Puma").textStyle(.brand)
            }
            .padding(.leading, Space.m).padding(.top, Space.s).padding(.bottom, Space.l)
            SideRow("Home", symbol: "square.grid.2x2", isSelected: library.page == .home) { library.page = .home }
            SideRow("Notetaker", symbol: "record.circle", isSelected: library.page == .notetaker) { library.page = .notetaker }
            Spacer()
            Hairline().padding(.vertical, Space.s)
            SideRow("Settings", symbol: "gearshape") { library.settings = .general }
        }
        .padding(.horizontal, Space.s).padding(.bottom, Space.m)
    }
}
