import Foundation
import PumaCore

/// The phone's one writer: Apple's model, on the phone itself. Titles and summaries never leave it.
public struct PhoneWriting: WritingService {
    public init() {}

    public func write(_ task: WritingTask, with writer: Writer, onText: @escaping @MainActor (String) -> Void) async throws -> String {
        try await AppleWriter.write(task, onText: onText)
    }

    public func isReady(_ writer: Writer) -> Bool { writer == .mac && AppleWriter.isReady }
}
