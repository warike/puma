#if os(macOS)
import AppKit
import SwiftUI

/// Draws the models: the island, the two windows, and the theme.
@MainActor public final class AppShell {
    private let app: AppModel
    private let isUnseen: Bool
    private let laysMenusOpen: Bool
    private let island: IslandWindow
    private var pages: [WindowsModel.Window: PageWindow] = [:]
    private var theme: Task<Void, Never>?
    private var comingBack: Task<Void, Never>?
    /// The menu bar shows the keys of the actions, so it is made again when they change.
    private var menuKeys: Task<Void, Never>?
    /// The icons of each window and the shapes they sit in, measured only while unseen: none in the app itself.
    public let islandRoom: EdgeProbe?
    private let rooms: [WindowsModel.Window: EdgeProbe]
    /// The open dropdown of each window.
    private let dropdowns: [WindowsModel.Window: Dropdowns] = [.library: Dropdowns(), .meeting: Dropdowns()]

    /// `isUnseen`: for a test. Nothing shows and nothing takes a click, but everything is drawn.
    public convenience init(app: AppModel, isUnseen: Bool = false) { self.init(app: app, isUnseen: isUnseen, laysMenusOpen: false) }

    /// `laysMenusOpen`: for a test that presses what is in them too.
    init(app: AppModel, isUnseen: Bool, laysMenusOpen: Bool) {
        self.app = app
        self.isUnseen = isUnseen
        self.laysMenusOpen = laysMenusOpen
        islandRoom = isUnseen ? EdgeProbe() : nil
        rooms = isUnseen ? [.library: EdgeProbe(), .meeting: EdgeProbe()] : [:]
        island = IslandWindow(app: app, isUnseen: isUnseen, room: islandRoom)
        if !isUnseen {
            menuKeys = Task { [app] in
                for await _ in Observations({ app.keyboard.live }) { NSApp.mainMenu = MainMenu.make(app: app) }
            }
        }
        app.windows.onShow = { [weak self] in self?.show($0, focus: $1) }
        app.windows.onHide = { [weak self] in self?.pages[$0]?.orderOut(nil) }
        theme = Task { [app] in
            for await theme in Observations({ app.preferences.theme }) { NSApp.appearance = Self.appearance(theme) }
        }
        comingBack = Task { [app] in
            for await _ in NotificationCenter.default.notifications(named: NSApplication.didBecomeActiveNotification).map({ _ in true }) { app.lookAgain() }
        }
    }

    /// The windows as they are drawn, for a picture.
    public var islandPanel: NSWindow { island.panel }
    var islandMenu: NSMenu { island.menu }
    public func window(_ window: WindowsModel.Window) -> NSWindow? { pages[window] }
    public func room(_ window: WindowsModel.Window) -> EdgeProbe? { rooms[window] }
    public func dropdowns(_ window: WindowsModel.Window) -> Dropdowns? { dropdowns[window] }

    private static func appearance(_ theme: Preferences.Theme) -> NSAppearance? {
        switch theme {
        case .system: nil
        case .light: NSAppearance(named: .aqua)
        case .dark: NSAppearance(named: .darkAqua)
        }
    }

    /// Comes up without taking the focus from a call, unless it was clicked for.
    private func show(_ window: WindowsModel.Window, focus: Bool) {
        let page = pages[window] ?? make(window)
        pages[window] = page
        page.orderFrontRegardless()
        guard focus, !isUnseen else { return }
        NSApp.activate()
        page.makeKeyAndOrderFront(nil)
        // AppKit would select the title, and the next key would replace it.
        page.makeFirstResponder(nil)
    }

    private func make(_ window: WindowsModel.Window) -> PageWindow {
        let onClose = { [app] in app.windows.didHide(window) }
        // Left, the window's toasts go to the pill, and a pointer that was on them holds their time no more.
        let onKey = { [app] (isKey: Bool) in
            if isKey { app.windows.didBecomeKey(window) } else {
                app.windows.didResignKey(window)
                app.toasts.hold(false)
            }
        }
        switch window {
        case .library:
            let content = LibraryPage(app: app).dropdownLayer(dropdowns[window] ?? Dropdowns()).toastLayer { WindowToasts(app: app, window: window) }.environment(\.laysMenusOpen, laysMenusOpen).environment(\.edgeProbe, rooms[window])
            let page = PageWindow(size: Metrics.library, isUnseen: isUnseen, content: content, onClose: onClose, onKey: onKey)
            page.center()
            return page
        case .meeting:
            let content = MeetingPage(app: app).dropdownLayer(dropdowns[window] ?? Dropdowns()).toastLayer { WindowToasts(app: app, window: window) }.environment(\.laysMenusOpen, laysMenusOpen).environment(\.edgeProbe, rooms[window])
            let page = PageWindow(size: Metrics.meeting, isUnseen: isUnseen, content: content, onClose: onClose, onKey: onKey)
            // At the side, so it leaves room for the call.
            let screen = NSScreen.main?.visibleFrame ?? .zero
            page.setFrameOrigin(NSPoint(x: screen.maxX - page.frame.width - Space.xl, y: screen.midY - page.frame.height / 2))
            return page
        }
    }
}
#endif
