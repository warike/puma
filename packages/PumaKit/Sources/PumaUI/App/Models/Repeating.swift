import Foundation

/// Does something again and again until the task is cancelled.
@MainActor func every(_ pause: Duration, _ act: @escaping @MainActor () -> Void) -> Task<Void, Never> {
    Task {
        while !Task.isCancelled {
            try? await Task.sleep(for: pause)
            if !Task.isCancelled { act() }
        }
    }
}

/// Does something once, later, unless the task is cancelled first.
@MainActor func later(_ pause: Duration, _ act: @escaping @MainActor () -> Void) -> Task<Void, Never> {
    Task {
        try? await Task.sleep(for: pause)
        if !Task.isCancelled { act() }
    }
}
