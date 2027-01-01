import Foundation

/// Puma's one kind of alert: a title, at most one line under it, at most one thing to do about it, and a cross.
public struct Toast: Identifiable, Equatable, Sendable {
    /// Only success, warning and danger carry a sign: a plain toast reads from its words alone.
    public enum Tone: Sendable { case plain, success, warning, danger }

    /// The one button, and what it does. Pressing it also takes the toast away.
    public struct Action: Sendable {
        public let name: String
        public let act: @MainActor @Sendable () -> Void

        public init(_ name: String, act: @escaping @MainActor @Sendable () -> Void) {
            self.name = name
            self.act = act
        }
    }

    public let id: UUID
    public let tone: Tone
    public let title: String
    public let line: String?
    public let action: Action?
    /// The person must act: no clock takes it away, only its button or the cross.
    public let isSticky: Bool

    public init(_ tone: Tone = .plain, _ title: String, line: String? = nil, action: Action? = nil, isSticky: Bool = false) {
        id = UUID()
        self.tone = tone
        self.title = title
        self.line = line
        self.action = action
        self.isSticky = isSticky
    }

    public static func == (a: Toast, b: Toast) -> Bool { a.id == b.id }
}

/// The toasts on show, newest first, and when each goes. Pure: the time is handed in, so a test moves it.
public struct ToastQueue: Sendable {
    public typealias Instant = ContinuousClock.Instant

    /// How long one stays while nobody points at it.
    public static let lasts = Duration.milliseconds(4_500)
    /// At least this is left once the pointer leaves, to finish reading.
    static let afterHold = Duration.milliseconds(800)
    /// The newest in front and two behind it; an older one goes.
    public static let inStack = 3

    public private(set) var toasts: [Toast] = []
    private var deadlines: [UUID: Instant] = [:]
    /// While the pointer is on them: the time each had left.
    private var left: [UUID: Duration]?

    public init() {}

    public var isHeld: Bool { left != nil }

    /// When the next one goes; nil while held, or when none has a clock.
    public var wake: Instant? { isHeld ? nil : deadlines.values.min() }

    /// In front. One with the same title goes, so a thing is said once. Past three the oldest goes, but one that waits
    /// for the person goes last.
    public mutating func add(_ toast: Toast, at now: Instant) {
        toasts = [toast] + toasts.filter { $0.title != toast.title }
        while toasts.count > Self.inStack { toasts.remove(at: toasts.indices.dropFirst().last { !toasts[$0].isSticky } ?? toasts.count - 1) }
        if !toast.isSticky {
            if isHeld { left?[toast.id] = Self.lasts } else { deadlines[toast.id] = now + Self.lasts }
        }
        keepOnlyShown()
    }

    public mutating func dismiss(_ id: UUID) {
        toasts.removeAll { $0.id == id }
        keepOnlyShown()
    }

    /// The pointer came onto them: the time stands still.
    public mutating func hold(at now: Instant) {
        guard !isHeld else { return }
        left = deadlines.mapValues { max($0 - now, .zero) }
        deadlines = [:]
    }

    /// The pointer left: the time runs again from where it stood.
    public mutating func release(at now: Instant) {
        guard let left else { return }
        deadlines = left.mapValues { now + max($0, Self.afterHold) }
        self.left = nil
    }

    /// Takes away the ones whose time is up.
    public mutating func expire(at now: Instant) {
        guard !isHeld else { return }
        toasts.removeAll { deadlines[$0.id].map { $0 <= now } ?? false }
        keepOnlyShown()
    }

    private mutating func keepOnlyShown() {
        let ids = Set(toasts.map(\.id))
        deadlines = deadlines.filter { ids.contains($0.key) }
        // With none left the pointer holds nothing: the next one runs its time, whatever the pointer does.
        left = toasts.isEmpty ? nil : left?.filter { ids.contains($0.key) }
    }
}
