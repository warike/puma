import Foundation
import PumaCore

struct WritingError: LocalizedError, Equatable { let errorDescription: String? }

#if os(macOS)
/// The three writers a person can choose from. Each gets the same task, through its own path on this Mac.
public struct MacWriting: WritingService {
    private let tools: Tools

    public init(tools: Tools = .mac) { self.tools = tools }

    public func write(_ task: WritingTask, with writer: Writer, onText: @escaping @MainActor (String) -> Void) async throws -> String {
        switch writer {
        case .mac: try await AppleWriter.write(task, onText: onText)
        case .claude: try await ClaudeWriter.write(task, tools: tools, onText: onText)
        case .chatgpt: try await ChatGPTWriter.write(task, tools: tools, onText: onText)
        }
    }

    /// This Mac: Apple Intelligence is on. A provider: its command line is here; whether it is signed in, `SignInTool` says.
    public func isReady(_ writer: Writer) -> Bool {
        guard let provider = writer.provider else { return AppleWriter.isReady }
        return tools.path(provider) != nil
    }
}
#endif
