import Foundation
import PumaCore

/// ChatGPT, through Codex on this Mac: Puma's own sign-in to it, or the person's. No tools, files, settings or saved session.
enum ChatGPTWriter {
    /// Everything Codex could do besides writing is off; it runs in an empty folder it may only read. Without the settings of its
    /// home it would look for its login in a file only: it is told where that home keeps it, so a refresh is saved there too.
    static func arguments(folder: String, store: String) -> [String] {
        let off = ["shell_tool", "unified_exec", "apps", "hooks", "browser_use", "computer_use", "image_generation", "in_app_browser", "standalone_web_search"]
        return ["exec", "--ephemeral", "--ignore-user-config", "--ignore-rules", "--skip-git-repo-check", "--sandbox", "read-only", "--color", "never",
                "-c", "cli_auth_credentials_store=\"\(store)\"", "--json", "-C", folder] + off.flatMap { ["--disable", $0] } + ["-"]
    }

    /// Codex takes one message: the same instructions and material every writer gets, the material marked as only something to read.
    static func message(_ task: WritingTask) -> String { "\(task.instructions)\n\n<material>\n\(task.material.text)\n</material>\n" }

    static func write(_ task: WritingTask, tools: Tools, onText: @escaping @MainActor (String) -> Void) async throws -> String {
        guard let path = tools.path(.chatgpt) else { throw Trouble.missing(.chatgpt) }
        guard let login = await tools.signedInCodexHome() else { throw Trouble.signedOut(.chatgpt) }
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("puma-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let run = ToolRun(path, arguments(folder: folder.path, store: tools.credentialStore(of: login.home)), environment: tools.environment(.chatgpt, home: login.home))
        try run.start()
        run.write(message(task), end: true)
        return try await run.answer(ChatGPTAnswer.self, from: .chatgpt, onText: onText)
    }
}

/// The answer as `codex exec --json` writes it, one event a line.
struct ChatGPTAnswer: AnswerReading {
    private struct Line: Decodable {
        struct Item: Decodable {
            let type: String?
            let text: String?
        }
        struct Failure: Decodable { let message: String? }
        let type: String
        let item: Item?
        let error: Failure?
        let message: String?
    }

    private(set) var text = ""

    /// The whole answer once the turn ends.
    mutating func read(_ json: String) throws -> String? {
        guard let line = try? JSONDecoder().decode(Line.self, from: Data(json.utf8)) else { return nil }
        switch line.type {
        case "item.started", "item.updated", "item.completed":
            if line.item?.type == "agent_message", let said = line.item?.text { text = said }
            return nil
        case "turn.completed":
            if text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { throw Trouble.empty(.chatgpt) }
            return text
        case "turn.failed", "error": throw Trouble.said(.chatgpt, line.error?.message ?? line.message ?? "")
        default: return nil
        }
    }
}
