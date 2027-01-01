#if os(macOS)
import AppKit
import PumaCore
import SwiftUI

/// The controls that float over every app: their place on the screen, the pointer, and their menu.
@MainActor final class IslandWindow {
    let panel: FloatingPanel
    private let app: AppModel
    private let isUnseen: Bool
    private var monitors: [Any] = []
    private var following: [Task<Void, Never>] = []
    private var pointer = IslandPointer()
    /// How wide the camera area is. Measured when the screens change, not at each move of the pointer.
    private var notch = IslandWindow.place.notch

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

    /// `room`: what a walk through the app measures in it.
    init(app: AppModel, isUnseen: Bool, room: EdgeProbe?) {
        self.app = app
        self.isUnseen = isUnseen
        panel = FloatingPanel(size: Metrics.Island.window, isUnseen: isUnseen,
                              content: FloatingControls(app: app, notch: Self.place.notch).environment(\.showsAllTips, isUnseen).environment(\.edgeProbe, room))
        app.island.onDrag = { [weak self] in self?.drag(by: $0, isDropped: $1) }
        settle()
        panel.orderFrontRegardless()
        following = [Task { [weak self] in
            for await _ in NotificationCenter.default.notifications(named: NSApplication.didChangeScreenParametersNotification).map({ _ in true }) { self?.settle() }
        }, Task { [weak self, app] in
            for await _ in Observations({ (app.preferences.place, app.preferences.side, app.preferences.height) }) { self?.settle() }
        }, Task { [weak self, app] in
            // The shape grows and shrinks under a pointer that stands still.
            for await _ in Observations({ (app.island.wings, app.island.panel, app.island.pointed, app.side) }) { self?.reshape() }
        }]
        if !isUnseen { followPointer() }
    }

    /// Puts it at the camera, or at its side of the screen.
    private func settle() {
        let origin: NSPoint, size: CGSize
        switch app.preferences.place {
        case .notch:
            let place = Self.place
            notch = place.notch
            size = Metrics.Island.window
            origin = NSPoint(x: place.middle - size.width / 2, y: place.top - size.height)
        case .side:
            let screen = Self.screen
            size = Metrics.Side.window
            origin = NSPoint(x: app.side == .left ? screen.minX : screen.maxX - size.width, y: screen.minY + (screen.height - size.height) * app.preferences.height)
        }
        panel.setFrame(NSRect(origin: origin, size: size), display: true)
        reshape()
    }

    private static var screen: NSRect { NSScreen.main?.visibleFrame ?? .zero }

    /// The window goes with the pointer, so each step is measured from where it already is.
    private func drag(by step: CGSize, isDropped: Bool) {
        panel.setFrameOrigin(NSPoint(x: panel.frame.minX + step.width, y: panel.frame.minY - step.height))
        pointer.forget()
        guard isDropped else { return }
        let screen = Self.screen, frame = panel.frame
        let pill = app.side == .left ? frame.minX : frame.maxX
        app.preferences.drop(at: pill < screen.midX ? .left : .right, height: (frame.minY - screen.minY) / (screen.height - frame.height))
        settle()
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
    }

    /// The island, its window or the screen changed: the shape is measured again, and the pointer may be on it now.
    private func reshape() {
        pointer.forget()
        if !monitors.isEmpty { look() }
    }

    private func look(_ event: NSEvent? = nil) { look(at: NSEvent.mouseLocation, isRightClick: event?.type == .rightMouseUp) }

    /// What a move of the pointer to this point of the screen does. A test can call it without the person's pointer. Far from
    /// the island it reads nothing and changes nothing.
    func look(at point: NSPoint, isRightClick: Bool = false) {
        if let isInside = pointer.move(to: point, reach: reach) {
            panel.ignoresMouseEvents = !isInside
            app.island.point(isInside: isInside)
        }
        guard pointer.isInside else { return }
        app.island.point(at: LiquidRow.icon(at: point.x - panel.frame.midX, in: IslandModel.choices))
        if isRightClick { showMenu() }
    }

    /// Where the black of what the island shows now is on the screen.
    private func reach() -> IslandReach {
        let island = app.island, frame = panel.frame
        switch app.preferences.place {
        case .notch:
            return IslandReach(outline: IslandLayout.outline(wings: island.wings, panel: island.panel, pointed: island.pointed, notch: notch), frame: frame)
        case .side: return IslandReach(areas: SideLayout.areas(wings: island.wings, panel: island.panel), isLeft: app.side == .left, frame: frame)
        }
    }

    // MARK: The menu

    private func showMenu() {
        menu.popUp(positioning: nil, at: NSEvent.mouseLocation, in: nil)
        look()
    }

    var menu: NSMenu {
        let menu = NSMenu()
        let title: NSMenuItem = NSMenuItem.sectionHeader(title: "Languages you speak")
        menu.addItem(title)
        for language in Language.all { menu.addItem(item(for: language)) }
        menu.addItem(NSMenuItem.separator())
        menu.addItem(ActItem("Open Puma") { [app] in app.openLibrary() })
        menu.addItem(ActItem("Settings…") { [app] in app.openLibrary(settings: .general) })
        menu.addItem(withTitle: "Quit Puma", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "")
        return menu
    }

    private func item(for language: Language) -> ActItem {
        let preferences = app.preferences
        return ActItem(language.name, isOn: preferences.languages.contains(language.code)) { preferences.toggle(language: language.code) }
    }
}
#endif
