import Foundation
import PumaCore

struct WritingError: LocalizedError { let errorDescription: String? }

/// The two writers a person can choose from.
public struct MacWriting: WritingService {
    public init() {}

    public func write(_ task: WritingTask, with writer: Writer, onText: @escaping @MainActor (String) -> Void) async throws -> String {
        switch writer {
        case .mac: try await AppleWriter.write(task, onText: onText)
        case .claude: try await ClaudeWriter.write(task, onText: onText)
        }
    }

    public func isReady(_ writer: Writer) -> Bool {
        switch writer {
        case .mac: AppleWriter.isReady
        case .claude: ClaudeWriter.path != nil
        }
    }
}
