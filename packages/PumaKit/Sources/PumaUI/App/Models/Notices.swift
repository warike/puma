import Foundation
import Observation

/// A line the app says to the person for a moment.
@MainActor @Observable public final class Notices {
    public private(set) var text: String?
    @ObservationIgnored private var hiding: Task<Void, Never>?

    public init() {}

    public func say(_ text: String, for seconds: Double = 1.5) {
        self.text = text
        hiding?.cancel()
        hiding = later(.seconds(seconds)) { [weak self] in self?.text = nil }
    }

    public func clear() {
        hiding?.cancel()
        text = nil
    }
}
