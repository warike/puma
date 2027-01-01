import Foundation
import PumaCore
import Testing

@Suite struct ToastQueueTests {
    private let start = ContinuousClock.now
    private func at(_ seconds: Double) -> ContinuousClock.Instant { start + .seconds(seconds) }
    private func titles(_ queue: ToastQueue) -> [String] { queue.toasts.map(\.title) }
    /// Sums of durations round below a nanosecond.
    private func wakes(_ queue: ToastQueue, at seconds: Double) -> Bool { queue.wake.map { abs(($0 - at(seconds)) / .milliseconds(1)) < 0.001 } ?? false }

    @Test func theNewestStandsInFrontAndOnlyThreeAreKept() {
        var queue = ToastQueue()
        for (second, title) in ["One", "Two", "Three", "Four"].enumerated() { queue.add(Toast(.plain, title), at: at(Double(second) / 10)) }
        #expect(titles(queue) == ["Four", "Three", "Two"])
    }

    @Test func aThingIsSaidOnce() {
        var queue = ToastQueue()
        queue.add(Toast(.plain, "Copied"), at: at(0))
        queue.add(Toast(.plain, "No speech heard"), at: at(0))
        queue.add(Toast(.success, "Copied"), at: at(1))
        #expect(titles(queue) == ["Copied", "No speech heard"])
    }

    @Test func oneGoesAfterFourAndAHalfSeconds() {
        var queue = ToastQueue()
        queue.add(Toast(.plain, "Copied"), at: at(0))
        #expect(wakes(queue, at: 4.5))
        queue.expire(at: at(4.49))
        #expect(titles(queue) == ["Copied"])
        queue.expire(at: at(4.5))
        #expect(queue.toasts.isEmpty && queue.wake == nil)
    }

    @Test func aStickyOneWaitsForThePerson() {
        var queue = ToastQueue()
        queue.add(Toast(.warning, "Puma can't paste yet", isSticky: true), at: at(0))
        #expect(queue.wake == nil)
        queue.expire(at: at(3_600))
        #expect(titles(queue) == ["Puma can't paste yet"])
        queue.dismiss(queue.toasts[0].id)
        #expect(queue.toasts.isEmpty)
    }

    @Test func pointingHoldsTheTimeAndLeavingRunsItOn() {
        var queue = ToastQueue()
        queue.add(Toast(.plain, "Copied"), at: at(0))
        queue.hold(at: at(3))
        #expect(queue.isHeld && queue.wake == nil)
        queue.expire(at: at(60))
        #expect(titles(queue) == ["Copied"], "held, it stays")
        queue.release(at: at(60))
        #expect(wakes(queue, at: 61.5), "the 1.5 s it had left")
        queue.expire(at: at(61.5))
        #expect(queue.toasts.isEmpty)
    }

    @Test func leavingAtTheLastMomentStillLeavesTimeToRead() {
        var queue = ToastQueue()
        queue.add(Toast(.plain, "Copied"), at: at(0))
        queue.hold(at: at(4.4))
        queue.release(at: at(10))
        #expect(wakes(queue, at: 10.8))
    }

    @Test func oneThatArrivesWhileHeldStartsItsClockWhenThePointerLeaves() {
        var queue = ToastQueue()
        queue.hold(at: at(0))
        queue.add(Toast(.plain, "Copied"), at: at(1))
        queue.release(at: at(20))
        #expect(wakes(queue, at: 24.5))
    }

    @Test func oneThatWaitsForThePersonIsNotPushedOut() {
        var queue = ToastQueue()
        queue.add(Toast(.warning, "Puma can't paste yet", isSticky: true), at: at(0))
        for title in ["One", "Two", "Three"] { queue.add(Toast(.plain, title), at: at(1)) }
        #expect(titles(queue) == ["Three", "Two", "Puma can't paste yet"])
    }

    @Test func aNewOneShowsBehindNothingEvenWhenTheOthersWait() {
        var queue = ToastQueue()
        for title in ["One", "Two", "Three"] { queue.add(Toast(.warning, title, isSticky: true), at: at(0)) }
        queue.add(Toast(.plain, "Copied"), at: at(1))
        #expect(titles(queue) == ["Copied", "Three", "Two"])
    }

    /// The pointer stood on the last one as it was closed: nothing is left to hold.
    @Test func closingTheLastOneWhileHeldLetsTheNextRun() {
        var queue = ToastQueue()
        queue.add(Toast(.plain, "Copied"), at: at(0))
        queue.hold(at: at(1))
        queue.dismiss(queue.toasts[0].id)
        queue.add(Toast(.plain, "No dictation yet"), at: at(2))
        #expect(!queue.isHeld && wakes(queue, at: 6.5))
    }

    @Test func aDroppedOneLeavesNoClockBehind() {
        var queue = ToastQueue()
        queue.add(Toast(.plain, "One"), at: at(0))
        for title in ["Two", "Three", "Four"] { queue.add(Toast(.plain, title, isSticky: true), at: at(1)) }
        #expect(titles(queue) == ["Four", "Three", "Two"] && queue.wake == nil)
    }
}
