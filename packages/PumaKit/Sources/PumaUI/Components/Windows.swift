import SwiftUI
#if os(macOS)
import AppKit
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
        let host = FirstClickHost(rootView: content)
        host.safeAreaRegions = []
        host.sizingOptions = []  // what is in it must not stretch the window, whose middle is where the pill stands
        contentView = host
        if isUnseen { Unseen.hide(self) }
    }

    override public var canBecomeKey: Bool { false }
    /// macOS would push it down, out of the menu bar.
    override public func constrainFrameRect(_ frame: NSRect, to screen: NSScreen?) -> NSRect { frame }
}

/// Takes a click although its window is not the one in use.
private final class FirstClickHost<Content: View>: NSHostingView<Content> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

/// The one way to keep a window from the person at the Mac, for a test and the walk. What is in it is drawn and answers
/// VoiceOver's questions, but it shows nowhere, takes no click, and stays out of Mission Control, the window cycle and
/// the Window menu. A process that makes one is no app of the person's (`leaveTheDock`).
@MainActor public enum Unseen {
    /// A plain window for a test, of this size, off every screen. What it holds is its `contentView`.
    public static func window(size: CGSize) -> NSWindow {
        let window = NSWindow(contentRect: NSRect(origin: .zero, size: size), styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        hide(window)
        // Below and left of every screen. A borderless window is not pulled back onto one.
        let screens = NSScreen.screens.reduce(NSRect.zero) { $0.union($1.frame) }
        window.setFrameOrigin(NSPoint(x: screens.minX - size.width - Metrics.offScreen, y: screens.minY - size.height - Metrics.offScreen))
        return window
    }

    /// A window that the app places itself. It stays where the app puts it, hidden there: the app measures its windows
    /// against their screen, how tall a page may grow and where the island stands, and off every screen it has none.
    static func hide(_ window: NSWindow) {
        leaveTheDock()
        window.alphaValue = 0
        window.ignoresMouseEvents = true
        window.collectionBehavior = [.transient, .ignoresCycle, .fullScreenNone]
        window.isExcludedFromWindowsMenu = true
    }

    /// A process that runs the app unseen, a test or the walk, leaves the Dock and the app switcher, and never comes to the
    /// front. One that is already out of them (a tool with no bundle starts so) stays as it is.
    public static func leaveTheDock() {
        if NSApplication.shared.activationPolicy() == .regular { NSApplication.shared.setActivationPolicy(.accessory) }
    }
}

/// A window whose page has a bar of its own.
public final class PageWindow: NSWindow, NSWindowDelegate {
    private let onClose: () -> Void
    /// It took the keyboard, or gave it up.
    private let onKey: (_ isKey: Bool) -> Void

    public init(size: CGSize, isUnseen: Bool, content: some View, onClose: @escaping () -> Void, onKey: @escaping (_ isKey: Bool) -> Void) {
        self.onClose = onClose
        self.onKey = onKey
        let room = NSScreen.main?.visibleFrame.size ?? size
        let fitting = NSSize(width: min(size.width, room.width - Metrics.screenMargin), height: min(size.height, room.height - Metrics.screenMargin))
        super.init(contentRect: NSRect(origin: .zero, size: fitting), styleMask: [.titled, .closable, .resizable, .miniaturizable, .fullSizeContentView],
                   backing: .buffered, defer: false)
        let grow = GrowWindow { [weak self] more in self?.grow(by: more) }
        let host = NSHostingController(rootView: content.scrollEdgeEffectHidden(true, for: .all).environment(\.growWindow, grow))
        host.safeAreaRegions = []  // with a margin for the title bar macOS blurs what scrolls near it
        contentViewController = host
        setContentSize(fitting)
        titleVisibility = .hidden
        toolbar = NSToolbar()  // empty: it puts the window's buttons on the line of the page's bar
        toolbarStyle = .unified
        titlebarAppearsTransparent = true
        isReleasedWhenClosed = false
        delegate = self
        if isUnseen { Unseen.hide(self) }
    }

    /// Taller by so much, as far as the screen lets it. Its top stays where it is. Not while the person drags it smaller.
    private func grow(by more: CGFloat) {
        guard more > 0, !inLiveResize, let room = screen?.visibleFrame else { return }
        let height = min(frame.height + more, room.height - Metrics.screenMargin)
        guard height > frame.height else { return }
        setFrame(NSRect(x: frame.minX, y: max(room.minY, frame.maxY - height), width: frame.width, height: height), display: true)
    }

    public func windowWillClose(_ notification: Notification) { onClose() }
    public func windowDidMiniaturize(_ notification: Notification) { onClose() }
    public func windowDidBecomeKey(_ notification: Notification) { onKey(true) }
    public func windowDidResignKey(_ notification: Notification) { onKey(false) }
}

#endif

/// Makes the page's window taller.
struct GrowWindow: Sendable {
    let grow: @MainActor @Sendable (CGFloat) -> Void
}

// A key by hand, not `@Entry`: its macro comes with Xcode only.
private struct GrowWindowKey: EnvironmentKey { static let defaultValue = GrowWindow { _ in } }

extension EnvironmentValues {
    var growWindow: GrowWindow {
        get { self[GrowWindowKey.self] }
        set { self[GrowWindowKey.self] = newValue }
    }
}

/// Makes the window of a scroll view taller, as far as the screen lets it, until all it holds shows.
private struct ShowsAll: ViewModifier {
    @Environment(\.growWindow) private var window
    @Environment(ToastRoom.self) private var toasts: ToastRoom?

    func body(content: Content) -> some View {
        content.onScrollGeometryChange(for: CGFloat.self) { $0.contentSize.height - $0.containerSize.height } action: {
            // The room a sheet makes for toasts for a moment is no reason to grow.
            if (toasts?.height ?? 0) == 0 { window.grow($1) }
        }
    }
}

extension View {
    /// On a scroll view: its window grows, as far as the screen lets it, until all it holds shows.
    public func growsWindowToShowAll() -> some View { modifier(ShowsAll()) }
}

#if os(macOS)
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
#endif
