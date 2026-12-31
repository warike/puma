import Foundation
import PumaCore

/// The command lines Puma signs in and writes through, where this Mac has them. Puma starts them unmodified, with no key of its own.
public struct Tools: Sendable {
    /// Where each may be. It is looked for each time it is needed, so one installed after Get is found without a restart.
    private let claude: [String]
    private let codex: [String]
    /// Puma's own Codex home. A sign-in that starts in Puma is kept there, by Codex, in the Keychain.
    let codexHome: URL
    /// The person's own Codex home, when they signed in to Codex themselves.
    let ownCodexHome: URL

    public init(claude: [String], codex: [String], codexHome: URL, ownCodexHome: URL) {
        self.claude = claude
        self.codex = codex
        self.codexHome = codexHome
        self.ownCodexHome = ownCodexHome
    }

    /// Where the usual installers put them.
    public static var mac: Tools {
        let home = NSHomeDirectory(), places = { (name: String) in [home + "/.local/bin/\(name)", "/opt/homebrew/bin/\(name)", "/usr/local/bin/\(name)"] }
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return Tools(claude: places("claude"), codex: places("codex"), codexHome: support.appendingPathComponent("Puma/codex"),
                     ownCodexHome: URL(fileURLWithPath: home).appendingPathComponent(".codex"))
    }

    func path(_ provider: Provider) -> String? {
        let places = switch provider {
        case .claude: claude
        case .chatgpt: codex
        }
        return places.first { FileManager.default.isExecutableFile(atPath: $0) }
    }

    /// Only what the command line needs: no keys from Puma's own environment. `home`: the Codex home it works in.
    func environment(_ provider: Provider, home: URL? = nil) -> [String: String] {
        let folder = path(provider).map { URL(fileURLWithPath: $0).deletingLastPathComponent().path } ?? "/usr/bin"
        var environment = ["HOME": NSHomeDirectory(), "USER": NSUserName(), "PATH": "\(folder):/usr/bin:/bin", "TMPDIR": NSTemporaryDirectory()]
        environment["CODEX_HOME"] = home?.path
        return environment
    }

    /// Puma's Codex home, with the one setting it holds and nothing else: Codex keeps its sign-in in the Keychain, not in a
    /// file. Nil: the setting could not be written, and nothing may sign in there.
    func preparedCodexHome() -> URL? {
        let config = codexHome.appendingPathComponent("config.toml"), setting = Data("cli_auth_credentials_store = \"keyring\"\n".utf8)
        if (try? Data(contentsOf: config)) != setting {
            try? FileManager.default.createDirectory(at: codexHome, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
            try? setting.write(to: config)
        }
        return (try? Data(contentsOf: config)) == setting ? codexHome : nil
    }

    /// Where a Codex home keeps its login: Puma's own in the Keychain; the person's where their settings say, a file unless
    /// they say otherwise.
    func credentialStore(of home: URL) -> String {
        home == codexHome ? "keyring" : Self.store(in: home.appendingPathComponent("config.toml"))
    }

    /// What the settings of a Codex home say about where its login is kept; a file when they say nothing. Only the top of the
    /// file counts, before its first [table]; what stands in a string or an array that runs over several lines is skipped.
    private static func store(in config: URL) -> String {
        let settings = (try? String(contentsOf: config, encoding: .utf8)) ?? ""
        var closing: String?, depth = 0
        for raw in settings.split(separator: "\n", omittingEmptySubsequences: false) {
            if let quotes = closing {
                if raw.contains(quotes) { closing = nil }
                continue
            }
            let (line, opens) = Self.code(raw)
            if depth > 0 {
                depth += opens
                continue
            }
            if line.isEmpty { continue }
            if line.hasPrefix("[") { break }
            let parts = line.split(separator: "=", maxSplits: 1).map { $0.trimmingCharacters(in: .whitespaces) }
            guard parts.count == 2 else { continue }
            let (key, value) = (parts[0], parts[1])
            if let quotes = ["\"\"\"", "'''"].first(where: { value.hasPrefix($0) }) {
                if !value.dropFirst(3).contains(quotes) { closing = quotes }
                continue
            }
            if value.hasPrefix("[") { depth = opens }
            guard key == "cli_auth_credentials_store" else { continue }
            return ["file", "keyring", "auto"].contains(Self.word(value)) ? Self.word(value) : "file"
        }
        return "file"
    }

    /// A line without its comment, and how many more brackets it opens than it closes, neither counted inside quotes.
    private static func code(_ line: Substring) -> (text: String, opens: Int) {
        var text = "", quote: Character?, opens = 0
        for letter in line {
            if let open = quote {
                if letter == open { quote = nil }
            } else if letter == "#" {
                break
            } else if letter == "\"" || letter == "'" {
                quote = letter
            } else if letter == "[" {
                opens += 1
            } else if letter == "]" {
                opens -= 1
            }
            text.append(letter)
        }
        return (text.trimmingCharacters(in: .whitespaces), opens)
    }

    /// A value as TOML writes one word: in quotes, or bare up to a space or a comment.
    private static func word(_ value: String) -> String {
        guard let quote = value.first, quote == "\"" || quote == "'" else { return String(value.prefix { $0 != " " && $0 != "#" }) }
        return String(value.dropFirst().prefix { $0 != quote })
    }

    /// The Codex home that is signed in: Puma's own first, then the person's. Nil: neither.
    func signedInCodexHome() async -> (home: URL, isOwn: Bool)? {
        guard let codex = path(.chatgpt) else { return nil }
        let homes = (preparedCodexHome().map { [($0, false)] } ?? []) + (FileManager.default.fileExists(atPath: ownCodexHome.path) ? [(ownCodexHome, true)] : [])
        for (home, isOwn) in homes where await ToolRun.output(codex, ["login", "status"], environment(.chatgpt, home: home)).status == 0 {
            return (home, isOwn)
        }
        return nil
    }
}

/// One run of a command line: what goes in, and its lines as they come out. Nothing here changes after `init`; the
/// `Process` and its pipes guard themselves with their own `lock`.
final class ToolRun: @unchecked Sendable {
    private let process = Process()
    private let input = Pipe(), output = Pipe()

    /// `errorsToo`: what it writes to standard error comes with its lines.
    init(_ path: String, _ arguments: [String], environment: [String: String], errorsToo: Bool = false) {
        process.executableURL = URL(fileURLWithPath: path)
        process.arguments = arguments
        process.environment = environment
        process.currentDirectoryURL = FileManager.default.temporaryDirectory
        process.standardInput = input
        process.standardOutput = output
        process.standardError = errorsToo ? output : FileHandle.nullDevice
    }

    /// A command line that stops before it read all it was given must not take Puma with it.
    private static let ignoresBrokenPipes: Void = { signal(SIGPIPE, SIG_IGN) }()

    /// The ends the command line has are closed here, so its output ends when it does.
    func start() throws {
        Self.ignoresBrokenPipes
        defer {
            try? output.fileHandleForWriting.close()
            try? input.fileHandleForReading.close()
        }
        try process.run()
    }

    var lines: AsyncLineSequence<FileHandle.AsyncBytes> { output.fileHandleForReading.bytes.lines }

    /// Writes beside the reading, so a long text cannot block it. `end`: nothing more comes.
    func write(_ text: String, end: Bool) {
        let data = Data(text.utf8), writing = input.fileHandleForWriting
        DispatchQueue.global().async {
            try? writing.write(contentsOf: data)
            if end { try? writing.close() }
        }
    }

    func stop() { if process.isRunning { process.terminate() } }

    func exitStatus() async -> Int32 {
        await withCheckedContinuation { done in
            DispatchQueue.global().async { [process] in
                process.waitUntilExit()
                done.resume(returning: process.terminationStatus)
            }
        }
    }

    /// Runs it to the end, for at most `patience` seconds. A command line that cannot start says so with -1.
    static func output(_ path: String, _ arguments: [String], _ environment: [String: String], patience: Double = 20) async -> (status: Int32, text: String) {
        let run = ToolRun(path, arguments, environment: environment, errorsToo: true)
        guard (try? run.start()) != nil else { return (-1, "") }
        run.write("", end: true)
        DispatchQueue.global().asyncAfter(deadline: .now() + patience) { run.stop() }
        return await withTaskCancellationHandler {
            var text = ""
            do { for try await line in run.lines { text += line + "\n" } } catch { return (-1, text) }
            return (await run.exitStatus(), text)
        } onCancel: { run.stop() }
    }
}

/// Reads a writer's answer one line at a time.
protocol AnswerReading {
    init()
    /// What is written so far.
    var text: String { get }
    /// The whole answer once this line ends it.
    mutating func read(_ line: String) throws -> String?
}

extension ToolRun {
    /// The answer, as it grows and once it is whole. A run that ends without one stopped halfway.
    func answer<Reading: AnswerReading>(_: Reading.Type, from provider: Provider, onText: @escaping @MainActor (String) -> Void) async throws -> String {
        try await withTaskCancellationHandler {
            var answer = Reading()
            for try await line in lines {
                let before = answer.text
                if let full = try answer.read(line) { return full }
                if answer.text != before { await onText(answer.text) }
            }
            try Task.checkCancellation()
            throw Trouble.stopped(provider)
        } onCancel: { stop() }
    }
}

/// What goes wrong in a command line, in the same words for each provider, with what to do next.
enum Trouble {
    static func missing(_ provider: Provider) -> WritingError {
        WritingError(errorDescription: "\(provider.tool) is not on this Mac. Get it in Settings, Summaries and answers, then try again.")
    }

    static func signedOut(_ provider: Provider) -> WritingError {
        WritingError(errorDescription: "\(provider.tool) is not signed in. Connect \(provider.name) in Settings, Summaries and answers, then try again.")
    }

    static func noNetwork(_ provider: Provider) -> WritingError {
        WritingError(errorDescription: "Puma could not reach \(provider.company). Check the network and try again.")
    }

    static func stopped(_ provider: Provider) -> WritingError {
        WritingError(errorDescription: "\(provider.tool) stopped before it finished. Try again.")
    }

    static func empty(_ provider: Provider) -> WritingError { WritingError(errorDescription: "\(provider.name) wrote nothing. Try again.") }

    static func said(_ provider: Provider, _ why: String) -> WritingError {
        if why.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return stopped(provider) }
        if isSignedOut(why) { return signedOut(provider) }
        if isOffline(why) { return noNetwork(provider) }
        return WritingError(errorDescription: "\(provider.name): \(why)")
    }

    static func isSignedOut(_ text: String) -> Bool {
        let text = text.lowercased()
        return ["not logged in", "please run /login", "log in again", "logged out", "401", "unauthorized", "not signed in"].contains { text.contains($0) }
    }

    static func isOffline(_ text: String) -> Bool {
        let text = text.lowercased()
        return ["enotfound", "econnrefused", "network", "could not resolve", "offline", "error sending request", "connection refused", "fetch failed"]
            .contains { text.contains($0) }
    }
}
