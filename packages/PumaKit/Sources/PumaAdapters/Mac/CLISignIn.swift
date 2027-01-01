#if os(macOS)
import Foundation
import PumaCore

/// Signs in through the providers' own command lines, unmodified: `claude auth login`, and `codex login --device-auth` in
/// Puma's own Codex home. Puma reads what they print, hands Claude the one code the person pasted, and keeps nothing.
public final class CLISignIn: SignInTool {
    private let tools: Tools
    private var runs: [Provider: ToolRun] = [:]
    private var readers: [Provider: Task<Void, Never>] = [:]

    public init(tools: Tools = .mac) { self.tools = tools }

    public func status(of provider: Provider) async -> Login {
        guard let path = tools.path(provider) else { return .missingTool }
        switch provider {
        case .claude: return SignInReading.claudeLogin(await ToolRun.output(path, ["auth", "status", "--json"], tools.environment(.claude)).text)
        case .chatgpt: return await tools.signedInCodexHome().map { .signedIn(Account(isOwnLogin: $0.isOwn)) } ?? .signedOut
        }
    }

    public func start(_ provider: Provider, onEvent: @escaping @MainActor (SignInEvent) -> Void) {
        cancel(provider)
        guard let path = tools.path(provider) else { return onEvent(.found(.missingTool)) }
        let run: ToolRun
        switch provider {
        case .claude: run = ToolRun(path, ["auth", "login"], environment: tools.environment(.claude), errorsToo: true)
        case .chatgpt:
            // Without its setting, Codex would keep the login in a file.
            guard let home = tools.preparedCodexHome() else { return onEvent(.refused("Puma could not prepare its folder for Codex.")) }
            run = ToolRun(path, ["login", "--device-auth"], environment: tools.environment(.chatgpt, home: home), errorsToo: true)
        }
        do { try run.start() } catch { return onEvent(.refused("\(provider.tool) did not start.")) }
        runs[provider] = run
        readers[provider] = Task { [weak self] in
            var reading = SignInReading(provider: provider)
            do {
                for try await line in run.lines {
                    if let event = reading.read(line, at: Date()) { onEvent(event) }
                }
            } catch { if !Task.isCancelled { onEvent(.refused("\(provider.tool) stopped.")) } }
            let status = await run.exitStatus()
            guard !Task.isCancelled, let self else { return }
            runs[provider] = nil
            if status == 0, case .signedIn(let account) = await self.status(of: provider) { onEvent(.accepted(account)) }
            else { onEvent(reading.ending(status: status)) }
        }
    }

    public func send(code: String, to provider: Provider) { runs[provider]?.write(code + "\n", end: false) }

    public func cancel(_ provider: Provider) {
        readers.removeValue(forKey: provider)?.cancel()
        runs.removeValue(forKey: provider)?.stop()
    }
}

/// What a command line prints while it signs in, read one line at a time.
struct SignInReading {
    let provider: Provider
    private var page: URL?
    private var code: String?
    private var minutes: Double?
    private var isOpened = false
    private var last = ""
    private var isOffline = false

    init(provider: Provider) { self.provider = provider }

    mutating func read(_ raw: String, at now: Date) -> SignInEvent? {
        let line = Self.plain(raw)
        guard !line.isEmpty else { return nil }
        last = line
        let lower = line.lowercased()
        if Trouble.isOffline(lower) { isOffline = true }
        if isOpened, lower.contains("expired") { return .expired }
        if isOpened, provider == .claude, lower.contains("invalid") || lower.contains("oauth error") { return .rejected }
        if page == nil, let found = Self.link(in: line) { page = found }
        if let found = Self.minutes(in: lower) { minutes = found }
        if provider == .chatgpt, code == nil, let found = Self.deviceCode(in: line) { code = found }
        guard !isOpened, let page, provider == .claude || code != nil else { return nil }
        isOpened = true
        let until = now.addingTimeInterval(minutes.map { $0 * 60 } ?? Provider.patience)
        return switch provider {
        case .claude: .opened(.pasteCode(page: page, until: until, isRetry: false))
        case .chatgpt: .opened(.enterCode(code: code ?? "", page: page, until: until))
        }
    }

    /// The command line ended without a login.
    func ending(status: Int32) -> SignInEvent {
        if isOffline { return .unreachable }
        return .refused(status == 0 || last.isEmpty ? "\(provider.tool) stopped before the sign-in finished." : last)
    }

    /// `claude auth status --json`.
    static func claudeLogin(_ json: String) -> Login {
        struct Status: Decodable {
            let loggedIn: Bool
            let subscriptionType: String?
        }
        let start = json.firstIndex(of: "{") ?? json.endIndex
        guard let status = try? JSONDecoder().decode(Status.self, from: Data(json[start...].utf8)), status.loggedIn else { return .signedOut }
        return .signedIn(Account(plan: status.subscriptionType.map { "Claude \($0.capitalized)" }, isOwnLogin: true))
    }

    /// Without the colours of a terminal.
    static func plain(_ line: String) -> String {
        line.replacingOccurrences(of: "\u{1B}\\[[0-9;]*[A-Za-z]", with: "", options: .regularExpression).trimmingCharacters(in: .whitespaces)
    }

    static func link(in line: String) -> URL? {
        guard let range = line.range(of: "https://[^\\s]+", options: .regularExpression) else { return nil }
        return URL(string: String(line[range]))
    }

    /// The short code Codex shows, such as K7QM-4DXF.
    static func deviceCode(in line: String) -> String? {
        line.range(of: "\\b[A-Z0-9]{4,}-[A-Z0-9]{4,}\\b", options: .regularExpression).map { String(line[$0]) }
    }

    static func minutes(in line: String) -> Double? {
        guard let range = line.range(of: "expires in [0-9]+ minute", options: .regularExpression) else { return nil }
        return Double(line[range].filter(\.isNumber))
    }
}
#endif
