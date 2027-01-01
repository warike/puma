#if os(macOS)
import Foundation
import PumaCore

/// Claude, through the person's own unmodified Claude Code on this Mac, signed in to their own account. Puma passes no key.
enum ClaudeWriter {
    /// No tools, settings, hooks or saved session: it only reads the material and writes text.
    static func arguments(_ instructions: String) -> [String] {
        ["-p", "--model", "sonnet", "--tools", "", "--setting-sources", "", "--strict-mcp-config", "--no-session-persistence",
         "--system-prompt", instructions, "--output-format", "stream-json", "--include-partial-messages", "--verbose"]
    }

    static func write(_ task: WritingTask, tools: Tools, onText: @escaping @MainActor (String) -> Void) async throws -> String {
        guard let path = tools.path(.claude) else { throw Trouble.missing(.claude) }
        let run = ToolRun(path, arguments(task.instructions), environment: tools.environment(.claude))
        try run.start()
        run.write(task.material.text, end: true)
        return try await run.answer(ClaudeAnswer.self, from: .claude, onText: onText)
    }
}

/// The answer as Claude Code writes it, one line of JSON at a time.
struct ClaudeAnswer: AnswerReading {
    private struct Line: Decodable {
        struct Event: Decodable {
            struct Delta: Decodable { let text: String? }
            let delta: Delta?
        }
        let type: String
        let event: Event?
        let result: String?
        let isError: Bool?

        enum CodingKeys: String, CodingKey { case type, event, result, isError = "is_error" }
    }

    private(set) var text = ""

    /// The whole answer once this line ends it.
    mutating func read(_ json: String) throws -> String? {
        guard let line = try? JSONDecoder().decode(Line.self, from: Data(json.utf8)) else { return nil }
        text += line.event?.delta?.text ?? ""
        guard line.type == "result" else { return nil }
        guard line.isError == true else {
            let full = line.result ?? text
            if full.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { throw Trouble.empty(.claude) }
            return full
        }
        throw Trouble.said(.claude, line.result ?? "")
    }
}
#endif
