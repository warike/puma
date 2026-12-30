import Foundation
import Observation

/// Which windows are on screen. The shell draws them; everyone else asks here.
@MainActor @Observable public final class WindowsModel {
    public enum Window: Sendable { case meeting, library }

    public private(set) var shown: Set<Window> = []
    /// The window the person was in last.
    @ObservationIgnored private var last: Window?
    /// `focus`: the person clicked for it, so it may take the keyboard.
    @ObservationIgnored var onShow: (_ window: Window, _ focus: Bool) -> Void = { _, _ in }
    @ObservationIgnored var onHide: (Window) -> Void = { _ in }

    public init() {}

    public func isShown(_ window: Window) -> Bool { shown.contains(window) }

    public func show(_ window: Window, focus: Bool = false) {
        shown.insert(window)
        if focus { last = window }
        onShow(window, focus)
    }

    /// Brings back the window the person was in, after macOS put another app in front of it.
    func showLast() { if let front { show(front, focus: true) } }

    /// The window the person was in, or else the one that came up by itself.
    var front: Window? { if let last, isShown(last) { last } else { shown.first } }

    /// The person clicked into it, or brought it back from the Dock.
    func didBecomeKey(_ window: Window) {
        shown.insert(window)
        last = window
    }

    public func hide(_ window: Window) {
        didHide(window)
        onHide(window)
    }

    /// The person closed it.
    func didHide(_ window: Window) { shown.remove(window) }
}
