import AppKit
import PumaCore
import SwiftUI

/// The black shape around the camera: its place on the screen, the pointer, and its menu.
@MainActor final class IslandWindow {
    let panel: FloatingPanel
    private let app: AppModel
    private let isUnseen: Bool
    private var monitors: [Any] = []
    private var following: [Task<Void, Never>] = []

    /// Where the camera is, or would be.
    private struct Place { let middle: CGFloat, top: CGFloat, notch: Double }

    /// The screen with a camera area, else the main one.
    private static var place: Place {
        let screen = NSScreen.screens.first { $0.safeAreaInsets.top > 0 } ?? NSScreen.main
        guard let screen else { return Place(middle: 0, top: 0, notch: Metrics.Island.notch) }
        guard let left = screen.auxiliaryTopLeftArea, let right = screen.auxiliaryTopRightArea else {
            return Place(middle: screen.frame.midX, top: screen.frame.maxY, notch: Metrics.Island.notch)
        }
        return Place(middle: (left.maxX + right.minX) / 2, top: screen.frame.maxY, notch: right.minX - left.maxX)
    }

    init(app: AppModel, isUnseen: Bool) {
        self.app = app
        self.isUnseen = isUnseen
        panel = FloatingPanel(size: Metrics.Island.window, isUnseen: isUnseen, content: IslandView(app: app, notch: Self.place.notch))
        app.island.onMore = { [weak self] in self?.showMenu() }
        settle()
        panel.orderFrontRegardless()
        following = [Task { [weak self] in
            for await _ in NotificationCenter.default.notifications(named: NSApplication.didChangeScreenParametersNotification).map({ _ in true }) { self?.settle() }
        }]
        if !isUnseen { followPointer() }
    }

    /// Puts it at the camera of the screens there are now.
    private func settle() {
        let place = Self.place, size = Metrics.Island.window
        panel.setFrame(NSRect(x: place.middle - size.width / 2, y: place.top - size.height, width: size.width, height: size.height), display: true)
    }

    // MARK: The pointer

    /// The window is larger than the shape, so it lets every click through but those on the black.
    private func followPointer() {
        let moves: NSEvent.EventTypeMask = [.mouseMoved, .leftMouseDragged]
        let other = NSEvent.addGlobalMonitorForEvents(matching: moves) { [weak self] _ in MainActor.assumeIsolated { self?.look() } }
        let own = NSEvent.addLocalMonitorForEvents(matching: moves.union(.rightMouseUp)) { [weak self] event in
            MainActor.assumeIsolated { self?.look(event) }
            return event
        }
        monitors = [other, own].compactMap(\.self)
        // The shape grows and shrinks under a pointer that stands still.
        following.append(Task { [weak self, app] in
            for await _ in Observations({ (app.island.wings, app.island.panel) }) { self?.look() }
        })
    }

    private func look(_ event: NSEvent? = nil) {
        let isInside = contains(NSEvent.mouseLocation)
        panel.ignoresMouseEvents = !isInside
        app.island.point(isInside: isInside)
        if isInside, event?.type == .rightMouseUp { showMenu() }
    }

    /// Whether a point of the screen is on the black shape.
    func contains(_ point: NSPoint) -> Bool {
        let outline = IslandLayout.outline(wings: app.island.wings, panel: app.island.panel, notch: Self.place.notch), reach = Metrics.Island.reach
        let across = abs(point.x - panel.frame.midX), down = panel.frame.maxY - point.y
        return across <= outline.width / 2 + reach && down <= outline.height + reach && down >= -reach
    }

    // MARK: The menu

    private func showMenu() {
        let menu = NSMenu(), preferences = app.preferences
        menu.addItem(.sectionHeader(title: "Languages you speak"))
        for language in Language.all {
            menu.addItem(ActItem(language.name, isOn: preferences.languages.contains(language.code)) { preferences.toggle(language: language.code) })
        }
        menu.addItem(.separator())
        menu.addItem(ActItem("Open Puma") { [app] in app.openLibrary() })
        menu.addItem(ActItem("Settings…") { [app] in app.openLibrary(settings: .general) })
        menu.addItem(ActItem("Quit Puma") { NSApp.terminate(nil) })
        menu.popUp(positioning: nil, at: NSEvent.mouseLocation, in: nil)
        look()
    }
}
