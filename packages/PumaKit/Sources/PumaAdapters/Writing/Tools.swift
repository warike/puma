#if os(macOS)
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

    /// The Codex home that is signed in, and where its login is: Puma's own first, in the Keychain; then, when it is surely
    /// signed out, the person's, when their own settings find a login and it is the only one, in the Keychain or in a file.
    /// With one in each, which may be two accounts, one their settings do not look at, or a look that cannot say (`codex
    /// login status` says 0 signed in, 1 not, anything else nothing), Puma cannot tell which account is meant: nil.
    func signedInCodexHome() async -> (home: URL, isOwn: Bool, store: String)? {
        guard let codex = path(.chatgpt) else { return nil }
        // Puma's own home goes first; only a sure "not signed in" there lets the person's be used.
        guard let home = preparedCodexHome() else { return nil }
        switch await look(codex, home, store: "keyring") {
        case 0: return (home, false, "keyring")
        case 1: break
        default: return nil
        }
        guard FileManager.default.fileExists(atPath: ownCodexHome.path), await look(codex, ownCodexHome, store: nil) == 0 else { return nil }
        let keyring = await look(codex, ownCodexHome, store: "keyring"), file = await look(codex, ownCodexHome, store: "file")
        switch (keyring, file) {
        case (0, 1): return (ownCodexHome, true, "keyring")
        case (1, 0): return (ownCodexHome, true, "file")
        default: return nil
        }
    }

    /// `codex login status`, looking only where `store` says, as `codex exec` is then told to; nil: where its settings say.
    private func look(_ codex: String, _ home: URL, store: String?) async -> Int32 {
        await ToolRun.output(codex, ["login", "status"] + (store.map { ["-c", Self.store($0)] } ?? []), environment(.chatgpt, home: home)).status
    }

    /// The setting that tells Codex where its login is.
    static func store(_ store: String) -> String { "cli_auth_credentials_store=\"\(store)\"" }
}

/// One run of a command line: what goes in, and its lines as they come out. Nothing here changes after `init`; the
/// `Process` and its pipes guard themselves with their own `lock`, and `Ending` with its own.
final class ToolRun: @unchecked Sendable {
    private let process = Process()
    private let input = Pipe(), output = Pipe()
    private let ending = Ending()
    private let writer = DispatchQueue(label: "Puma.ToolRun.write")

    /// `errorsToo`: what it writes to standard error comes with its lines.
    init(_ path: String, _ arguments: [String], environment: [String: String], errorsToo: Bool = false) {
        process.executableURL = URL(fileURLWithPath: path)
        process.arguments = arguments
        process.environment = environment
        process.currentDirectoryURL = FileManager.default.temporaryDirectory
        process.standardInput = input
        process.standardOutput = output
        process.standardError = errorsToo ? output : FileHandle.nullDevice
        // Stopped by a signal is not an answer: -1, never a code a command line could have said.
        process.terminationHandler = { [ending] in ending.end($0.terminationReason == .exit ? $0.terminationStatus : -1) }
    }

    /// A command line that stops before it read all it was given must not take Puma with it.
    private static let ignoresBrokenPipes: Void = { signal(SIGPIPE, SIG_IGN) }()

    /// The ends the command line has are closed here, so its output ends when it does. Work that was stopped starts nothing,
    /// so no meeting goes to a writer after it was called off.
    func start() throws {
        Self.ignoresBrokenPipes
        defer {
            try? output.fileHandleForWriting.close()
            try? input.fileHandleForReading.close()
        }
        do {
            try Task.checkCancellation()
            try process.run()
        } catch {
            ending.end(-1)
            throw error
        }
    }

    /// Its lines as they come, each run on its own: `FileHandle.bytes` reads every handle of the app one after another,
    /// each read holding a thread of the shared pool, so one command line that waits, as a sign-in waits for its code,
    /// held up what every other one said, even one that had ended. Read once, as the lines end: \n, \r or \r\n.
    var lines: AsyncThrowingStream<String, Error> {
        let reading = output.fileHandleForReading
        return AsyncThrowingStream { found in
            let cutting = Cutting()
            reading.readabilityHandler = { handle in
                var chunk = [UInt8](repeating: 0, count: 65_536)
                let count = read(handle.fileDescriptor, &chunk, chunk.count), error = errno
                if count > 0 {
                    for line in cutting.add(chunk[..<count]) { found.yield(line) }
                    return
                }
                if count < 0, error == EINTR || error == EAGAIN { return }
                handle.readabilityHandler = nil
                if let last = cutting.rest() { found.yield(last) }
                found.finish(throwing: count < 0 ? POSIXError(POSIXErrorCode(rawValue: error) ?? .EIO) : nil)
            }
            found.onTermination = { _ in reading.readabilityHandler = nil }
        }
    }

    /// Writes beside the reading, so a long text cannot block it. `end`: nothing more comes. On a queue of its own, which
    /// gets a thread even when every one of the shared pool is taken (AppKit parks them all while it animates), so what the
    /// command line is given never waits for the pool; and one after another, in the order they were asked.
    func write(_ text: String, end: Bool) {
        let data = Data(text.utf8), writing = input.fileHandleForWriting
        writer.async {
            try? writing.write(contentsOf: data)
            if end { try? writing.close() }
        }
    }

    func stop() { if process.isRunning { process.terminate() } }

    /// Told by the process when it ends: no thread waits for it.
    func exitStatus() async -> Int32 { await withCheckedContinuation { ending.wait($0) } }

    /// Runs it to the end, for at most `patience` seconds. A command line that cannot start says so with -1.
    static func output(_ path: String, _ arguments: [String], _ environment: [String: String], patience: Double = 20) async -> (status: Int32, text: String) {
        let run = ToolRun(path, arguments, environment: environment, errorsToo: true)
        guard (try? run.start()) != nil else { return (-1, "") }
        run.write("", end: true)
        // Like the writing, on a queue of its own: patience that waits for a free thread of the shared pool has no end.
        DispatchQueue(label: "Puma.ToolRun.patience").asyncAfter(deadline: .now() + patience) { run.stop() }
        return await withTaskCancellationHandler {
            var text = ""
            do { for try await line in run.lines { text += line + "\n" } } catch { return (-1, text) }
            return (await run.exitStatus(), text)
        } onCancel: { run.stop() }
    }
}

/// Cuts what a run writes into lines. Told by one reading at a time; `lock` guards it all the same.
final class Cutting: @unchecked Sendable {
    private let lock = NSLock()
    private var held: [UInt8] = []
    private var afterReturn = false

    /// The lines this piece ends.
    func add(_ piece: ArraySlice<UInt8>) -> [String] {
        lock.withLock {
            var ended: [String] = []
            for byte in piece {
                defer { afterReturn = byte == 13 }
                if byte == 10, afterReturn { continue }
                if byte == 10 || byte == 13 {
                    ended.append(String(decoding: held, as: UTF8.self))
                    held = []
                } else { held.append(byte) }
            }
            return ended
        }
    }

    /// The last line, when it has no end.
    func rest() -> String? { lock.withLock { held.isEmpty ? nil : String(decoding: held, as: UTF8.self) } }
}

/// How a run ended, once it did, and who waits for it. `lock` guards both.
private final class Ending: @unchecked Sendable {
    private let lock = NSLock()
    private var status: Int32?
    private var waiting: [CheckedContinuation<Int32, Never>] = []

    func end(_ status: Int32) {
        let waiting = lock.withLock {
            self.status = self.status ?? status
            defer { self.waiting = [] }
            return self.waiting
        }
        for one in waiting { one.resume(returning: status) }
    }

    func wait(_ one: CheckedContinuation<Int32, Never>) {
        let status: Int32? = lock.withLock {
            if self.status == nil { waiting.append(one) }
            return self.status
        }
        if let status { one.resume(returning: status) }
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
        WritingError(errorDescription: "\(provider.tool) is not on this Mac. Get it in Settings, Agents, then try again.")
    }

    static func signedOut(_ provider: Provider) -> WritingError {
        WritingError(errorDescription: "\(provider.tool) is not signed in. Connect \(provider.name) in Settings, Agents, then try again.")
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
#endif
