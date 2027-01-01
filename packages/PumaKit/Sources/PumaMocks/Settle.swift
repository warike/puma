import Foundation

/// Lets the work that was started run, until `isDone`: the one way a test waits. False: it never was within `bound`, a
/// limit only to fail by, counted on the clock so that a slow `isDone` cannot stretch it. It waits for something to
/// happen; that something has not happened is shown on time the test drives, never by waiting a while.
public func settle(within bound: Duration = .seconds(30), isolation: isolated (any Actor)? = #isolation, until isDone: () -> Bool) async -> Bool {
    let end = ContinuousClock.now + bound
    while !isDone(), ContinuousClock.now < end { try? await Task.sleep(for: .milliseconds(5)) }
    return isDone()
}
