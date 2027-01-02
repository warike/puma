import Foundation
import Observation
import PumaCore

/// The toasts on show: Puma's one kind of alert. The shell puts them in the window in front, or else where the cards of
/// the pill appear.
@MainActor @Observable public final class Toasts {
    public private(set) var queue = ToastQueue()
    /// What time it is; a test hands in its own and moves it.
    @ObservationIgnored var now: () -> ContinuousClock.Instant = { ContinuousClock.now }
    @ObservationIgnored private var waking: Task<Void, Never>?
    /// The toasts VoiceOver has said, of those on show.
    @ObservationIgnored private var said: Set<UUID> = []

    public init() {}

    /// Newest first.
    public var all: [Toast] { queue.toasts }
    public var front: Toast? { queue.toasts.first }

    public func show(_ toast: Toast) {
        queue.add(toast, at: now())
        wake()
    }

    public func dismiss(_ id: UUID) {
        queue.dismiss(id)
        wake()
    }

    /// Whether VoiceOver says it as it shows: yes the first time, and never again, though another tab's stack or the
    /// sheet's shows it anew.
    public func say(_ id: UUID) -> Bool {
        said.formIntersection(all.map(\.id))
        return all.contains { $0.id == id } && said.insert(id).inserted
    }

    /// Once what it asked is done.
    func dismiss(titled title: String) { for toast in all where toast.title == title { dismiss(toast.id) } }

    /// Its button: does what it says, and the toast goes.
    public func act(on toast: Toast) {
        dismiss(toast.id)
        toast.action?.act()
    }

    /// The pointer is on them, or left them.
    public func hold(_ isHeld: Bool) {
        if isHeld { queue.hold(at: now()) } else { queue.release(at: now()) }
        wake()
    }

    /// Takes away the ones whose time is up. The clock calls it; a test calls it after moving the time.
    func expire() {
        queue.expire(at: now())
        wake()
    }

    private func wake() {
        waking?.cancel()
        guard let next = queue.wake else { return }
        waking = later(max(next - now(), .zero)) { [weak self] in self?.expire() }
    }
}
