import Foundation

/// The time an adapter or a model waits by: the system's own, or one a test drives (`DrivenTime` in PumaMocks), so a
/// slow machine cannot end a wait the test holds open, nor a fast one hide a fault.
public struct Time {
    public let now: @MainActor () -> Date
    /// Returns early when the task is cancelled.
    public let pause: @MainActor (_ seconds: Double) async -> Void

    public init(now: @escaping @MainActor () -> Date, pause: @escaping @MainActor (_ seconds: Double) async -> Void) {
        self.now = now
        self.pause = pause
    }

    public static var system: Time { Time(now: Date.init, pause: { try? await Task.sleep(for: .seconds($0)) }) }
}
