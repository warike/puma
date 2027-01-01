import Foundation
import PumaCore

/// Time the test drives: each pause moves it on by as long as was asked, or, while it stands still, not at all. The
/// test awaits the task that pauses, never the clock.
@MainActor public final class DrivenTime {
    private let start = Date(timeIntervalSinceReferenceDate: 0)
    private let isStill: Bool
    public private(set) var seconds = 0.0
    public private(set) var pauses = 0

    public init(isStill: Bool = false) { self.isStill = isStill }

    public var time: Time {
        Time(now: { [unowned self] in start.addingTimeInterval(seconds) }, pause: { [unowned self] in
            pauses += 1
            if !isStill { seconds += $0 }
            await Task.yield()
        })
    }
}
