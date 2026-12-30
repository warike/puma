import Foundation
import Observation

/// Which windows are on screen. The shell draws them; everyone else asks here.
@MainActor @Observable public final class WindowsModel {
    public enum Window: Sendable { case meeting, library }

    public private(set) var shown: Set<Window> = []
    /// `focus`: the person clicked for it, so it may take the keyboard.
    @ObservationIgnored var onShow: (_ window: Window, _ focus: Bool) -> Void = { _, _ in }
    @ObservationIgnored var onHide: (Window) -> Void = { _ in }

    public init() {}

    public func isShown(_ window: Window) -> Bool { shown.contains(window) }

    public func show(_ window: Window, focus: Bool = false) {
        shown.insert(window)
        onShow(window, focus)
    }

    public func hide(_ window: Window) {
        didHide(window)
        onHide(window)
    }

    /// The person closed it.
    func didHide(_ window: Window) { shown.remove(window) }
}
