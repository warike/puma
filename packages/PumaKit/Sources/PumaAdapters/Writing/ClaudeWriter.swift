import Foundation
import PumaCore

/// Claude, through the Claude Code this Mac is signed in to.
enum ClaudeWriter {
    static var path: String? {
        [NSHomeDirectory() + "/.local/bin/claude", "/opt/homebrew/bin/claude", "/usr/local/bin/claude"]
            .first { FileManager.default.isExecutableFile(atPath: $0) }
    }

    /// No tools, settings, hooks or saved session: it only reads the material and writes text.
    static func arguments(_ instructions: String) -> [String] {
        ["-p", "--model", "sonnet", "--tools", "", "--setting-sources", "", "--strict-mcp-config", "--no-session-persistence",
         "--system-prompt", instructions, "--output-format", "stream-json", "--include-partial-messages", "--verbose"]
    }

    static func write(_ task: WritingTask, onText: @escaping @MainActor (String) -> Void) async throws -> String {
        guard let path else { throw WritingError(errorDescription: "Claude Code is not installed on this Mac.") }
        let process = Process(), input = Pipe(), output = Pipe()
        process.executableURL = URL(fileURLWithPath: path)
        process.arguments = arguments(task.instructions)
        process.environment = ["HOME": NSHomeDirectory(), "USER": NSUserName(), "PATH": "/usr/bin:/bin", "TMPDIR": NSTemporaryDirectory()]
        process.currentDirectoryURL = FileManager.default.temporaryDirectory
        process.standardInput = input
        process.standardOutput = output
        process.standardError = FileHandle.nullDevice
        try process.run()
        let material = Data(task.material.utf8), writing = input.fileHandleForWriting
        DispatchQueue.global().async {
            try? writing.write(contentsOf: material)
            try? writing.close()
        }
        return try await withTaskCancellationHandler {
            var answer = ClaudeAnswer()
            for try await line in output.fileHandleForReading.bytes.lines {
                let before = answer.text
                if let full = try answer.read(line) { return full }
                if answer.text != before { await onText(answer.text) }
            }
            try Task.checkCancellation()
            throw WritingError(errorDescription: "Claude stopped without an answer.")
        } onCancel: { process.terminate() }
    }
}

/// The answer as Claude Code writes it, one line of JSON at a time.
struct ClaudeAnswer {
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
        guard line.isError == true else { return line.result ?? text }
        let why = line.result ?? "", isSignedOut = why.contains("login") || why.contains("logged")
        throw WritingError(errorDescription: isSignedOut ? "Claude Code is not signed in. Open Terminal, run claude and sign in once." : "Claude: \(why)")
    }
}
