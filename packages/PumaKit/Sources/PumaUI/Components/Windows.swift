import AppKit
import SwiftUI

/// Floats over every app and space, and never takes the focus from the one being typed in.
public final class FloatingPanel: NSPanel {
    /// `isUnseen`: for a test that must not show anything or take a click.
    public init(size: CGSize, isUnseen: Bool, content: some View) {
        super.init(contentRect: NSRect(origin: .zero, size: size), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        // Above the menu bar, whose room it shares with the camera.
        level = NSWindow.Level(rawValue: NSWindow.Level.statusBar.rawValue + 1)
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        hidesOnDeactivate = false
        canHide = false  // hiding the app hides its windows; dictating goes on
        isReleasedWhenClosed = false
        ignoresMouseEvents = true
        alphaValue = isUnseen ? 0 : 1
        let host = FirstClickHost(rootView: content)
        host.safeAreaRegions = []
        host.sizingOptions = []  // what is in it must not stretch the window, whose middle is where the pill stands
        contentView = host
    }

    override public var canBecomeKey: Bool { false }
    /// macOS would push it down, out of the menu bar.
    override public func constrainFrameRect(_ frame: NSRect, to screen: NSScreen?) -> NSRect { frame }
}

/// Takes a click although its window is not the one in use.
private final class FirstClickHost<Content: View>: NSHostingView<Content> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

/// A window whose page has a bar of its own.
public final class PageWindow: NSWindow, NSWindowDelegate {
    private let onClose: () -> Void
    private let onKey: () -> Void

    public init(size: CGSize, isUnseen: Bool, content: some View, onClose: @escaping () -> Void, onKey: @escaping () -> Void) {
        self.onClose = onClose
        self.onKey = onKey
        let room = NSScreen.main?.visibleFrame.size ?? size
        let fitting = NSSize(width: min(size.width, room.width - Metrics.screenMargin), height: min(size.height, room.height - Metrics.screenMargin))
        super.init(contentRect: NSRect(origin: .zero, size: fitting), styleMask: [.titled, .closable, .resizable, .miniaturizable, .fullSizeContentView],
                   backing: .buffered, defer: false)
        let host = NSHostingController(rootView: content.scrollEdgeEffectHidden(true, for: .all))
        host.safeAreaRegions = []  // with a margin for the title bar macOS blurs what scrolls near it
        contentViewController = host
        setContentSize(fitting)
        titleVisibility = .hidden
        toolbar = NSToolbar()  // empty: it puts the window's buttons on the line of the page's bar
        toolbarStyle = .unified
        titlebarAppearsTransparent = true
        isReleasedWhenClosed = false
        ignoresMouseEvents = isUnseen
        alphaValue = isUnseen ? 0 : 1
        delegate = self
    }

    public func windowWillClose(_ notification: Notification) { onClose() }
    public func windowDidMiniaturize(_ notification: Notification) { onClose() }
    public func windowDidBecomeKey(_ notification: Notification) { onKey() }
}

/// A menu item that knows what to do.
public final class ActItem: NSMenuItem {
    private let act: () -> Void

    public init(_ title: String, key: String = "", isOn: Bool = false, act: @escaping () -> Void) {
        self.act = act
        super.init(title: title, action: #selector(run), keyEquivalent: key)
        target = self
        state = isOn ? .on : .off
    }

    @available(*, unavailable) required init(coder: NSCoder) { fatalError("built in code only") }

    @objc private func run() { act() }
}
