import Foundation

/// A company whose model can write summaries and answers. Puma reaches it only through the company's own command line on
/// this Mac, and signs in only through that command line. Its name is said in words: no logo.
public enum Provider: String, Sendable, CaseIterable, Identifiable {
    case claude, chatgpt

    public var id: Self { self }

    public var name: String {
        switch self {
        case .claude: "Claude"
        case .chatgpt: "ChatGPT"
        }
    }

    public var company: String {
        switch self {
        case .claude: "Anthropic"
        case .chatgpt: "OpenAI"
        }
    }

    /// The command line Puma signs in and writes through.
    public var tool: String {
        switch self {
        case .claude: "Claude Code"
        case .chatgpt: "Codex"
        }
    }

    /// Where the person signs in.
    public var site: String {
        switch self {
        case .claude: "claude.ai"
        case .chatgpt: "chatgpt.com"
        }
    }

    /// The company's own page that tells how to get its command line.
    public var install: URL {
        switch self {
        case .claude: URL(string: "https://code.claude.com/docs/en/setup") ?? URL(fileURLWithPath: "/")
        case .chatgpt: URL(string: "https://developers.openai.com/codex/cli") ?? URL(fileURLWithPath: "/")
        }
    }

    public var writer: Writer {
        switch self {
        case .claude: .claude
        case .chatgpt: .chatgpt
        }
    }

    /// What the person must know before they pick it, in the same words wherever it can be picked. `Material` is what is sent.
    public var sent: String { "Your meetings go to \(company) through \(tool) on this Mac: their \(Self.material)" }
    /// What of a meeting a provider gets.
    public static let material = "words, titles, guests and notes"

    /// How long a sign-in waits for the person when the command line does not say: Claude Code's own wait.
    public static let patience: TimeInterval = 10 * 60
}
