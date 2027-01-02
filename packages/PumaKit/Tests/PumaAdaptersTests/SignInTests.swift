#if os(macOS)
import Foundation
@testable import PumaAdapters
import PumaCore
import PumaMocks
import Testing

/// `CLISignIn` against the stand-in command lines of `FakeTools`: Puma never signs anyone in for real in a test.
@MainActor @Suite struct CLISignInTests {
    private final class Heard {
        var events: [SignInEvent] = []
    }

    @Test func aMissingCommandLineIsSaid() async {
        let none = Tools(claude: [], codex: [], codexHome: URL(fileURLWithPath: "/nowhere"), ownCodexHome: URL(fileURLWithPath: "/nowhere"))
        #expect(await CLISignIn(tools: none).status(of: .claude) == .missingTool)
        #expect(await CLISignIn(tools: none).status(of: .chatgpt) == .missingTool)
    }

    @Test func aCommandLineInstalledAfterGetIsFoundWithoutARestart() async throws {
        let fake = try FakeTools()
        defer { fake.remove() }
        let codex = fake.folder.appendingPathComponent("codex"), away = fake.folder.appendingPathComponent("codex-away")
        try FileManager.default.moveItem(at: codex, to: away)
        let signIn = CLISignIn(tools: fake.tools)
        #expect(await signIn.status(of: .chatgpt) == .missingTool)
        try FileManager.default.moveItem(at: away, to: codex)
        #expect(await signIn.status(of: .chatgpt) == .signedOut)
    }

    @Test func aLoginThatIsThereIsFound() async throws {
        let fake = try FakeTools(signedIn: ["claude", "own-codex"])
        defer { fake.remove() }
        let signIn = CLISignIn(tools: fake.tools)
        #expect(await signIn.status(of: .claude) == .signedIn(Account(plan: "Claude Pro", isOwnLogin: true)))
        #expect(await signIn.status(of: .chatgpt) == .signedIn(Account(isOwnLogin: true)))
        #expect(await CLISignIn(tools: try FakeTools().tools).status(of: .claude) == .signedOut)
    }

    @Test func claudeOpensItsPageAndTakesThePastedCode() async throws {
        let fake = try FakeTools()
        defer { fake.remove() }
        let signIn = CLISignIn(tools: fake.tools), heard = Heard()
        signIn.start(.claude) { heard.events.append($0) }
        #expect(await settle { !heard.events.isEmpty })
        guard case .opened(.pasteCode(let page, _, false)) = heard.events.first else { Issue.record("no page: \(heard.events)"); return }
        #expect(page.absoluteString == "https://claude.ai/oauth/authorize?code=true")
        signIn.send(code: "good-code-0123456789#state-1234", to: .claude)
        #expect(await settle { heard.events.count > 1 })
        #expect(heard.events.last == .accepted(Account(plan: "Claude Pro", isOwnLogin: true)))
    }

    @Test func aWrongCodeIsRejected() async throws {
        let fake = try FakeTools()
        defer { fake.remove() }
        let signIn = CLISignIn(tools: fake.tools), heard = Heard()
        signIn.start(.claude) { heard.events.append($0) }
        #expect(await settle { !heard.events.isEmpty })
        signIn.send(code: "an old code", to: .claude)
        #expect(await settle { heard.events.count > 2 })
        #expect(heard.events.dropFirst().first == .rejected)
        guard case .refused = heard.events.last else { Issue.record("not refused: \(heard.events)"); return }
    }

    @Test func codexShowsACodeAndSeesTheSignInFinish() async throws {
        let fake = try FakeTools()
        defer { fake.remove() }
        let signIn = CLISignIn(tools: fake.tools), heard = Heard(), started = Date()
        signIn.start(.chatgpt) { heard.events.append($0) }
        #expect(await settle { heard.events.count > 1 })
        guard case .opened(.enterCode(let code, let page, let until)) = heard.events.first else { Issue.record("no code: \(heard.events)"); return }
        #expect(code == "K7QM-4DXF" && page.absoluteString == "https://auth.openai.com/codex/device")
        #expect(abs(until.timeIntervalSince(started) - 900) < 30)
        #expect(heard.events.last == .accepted(Account(isOwnLogin: false)))
        #expect(fake.read("puma-home/config.toml").contains(#"cli_auth_credentials_store = "keyring""#))
    }

    @Test(arguments: [(Provider.claude, "offline", SignInEvent.unreachable), (.chatgpt, "offline", .unreachable), (.chatgpt, "expired", .expired)])
    func aSignInThatCannotFinishSaysWhy(provider: Provider, mode: String, event: SignInEvent) async throws {
        let fake = try FakeTools(mode: mode)
        defer { fake.remove() }
        let signIn = CLISignIn(tools: fake.tools), heard = Heard()
        signIn.start(provider) { heard.events.append($0) }
        #expect(await settle { heard.events.contains(event) })
    }

    /// Claude waits for the code the person has not pasted yet; ChatGPT, asked meanwhile, still says what stops it.
    @Test func aSignInWaitingForItsCodeHoldsUpNoOther() async throws {
        let waiting = try FakeTools(), offline = try FakeTools(mode: "offline")
        defer { waiting.remove(); offline.remove() }
        let claude = CLISignIn(tools: waiting.tools), chatgpt = CLISignIn(tools: offline.tools), heard = Heard()
        defer { claude.cancel(.claude) }
        claude.start(.claude) { heard.events.append($0) }
        #expect(await settle { heard.events.contains { if case .opened(.pasteCode) = $0 { true } else { false } } }, "\(heard.events)")
        chatgpt.start(.chatgpt) { heard.events.append($0) }
        #expect(await settle { heard.events.contains(.unreachable) }, "ChatGPT waited for Claude's code: \(heard.events)")
    }

    @Test func puma_sCodexHomeAlwaysKeepsItsLoginInTheKeychain() throws {
        let fake = try FakeTools()
        defer { fake.remove() }
        for settings in ["model = \"x\"\n", "note = \"\"\"\ncli_auth_credentials_store = \"keyring\"\n\"\"\"\n", "cli_auth_credentials_store_x = \"keyring\"\n"] {
            try Data(settings.utf8).write(to: fake.folder.appendingPathComponent("puma-home/config.toml"))
            #expect(fake.tools.preparedCodexHome() != nil)
            #expect(fake.read("puma-home/config.toml") == "cli_auth_credentials_store = \"keyring\"\n", "\(settings)")
        }
    }

    @Test func anExpiredWordBeforeThePageOpensIsNotTheEnd() {
        var reading = SignInReading(provider: .claude)
        #expect(reading.read("Your last session expired; signing in again", at: Date()) == nil)
    }

    @Test func cancelStopsTheCommandLine() async throws {
        let fake = try FakeTools()
        defer { fake.remove() }
        let signIn = CLISignIn(tools: fake.tools), heard = Heard()
        signIn.start(.claude) { heard.events.append($0) }
        #expect(await settle { !heard.events.isEmpty })
        let pid = Int32(fake.read("login.pid").trimmingCharacters(in: .whitespacesAndNewlines)) ?? 0
        #expect(pid > 0 && kill(pid, 0) == 0)
        signIn.cancel(.claude)
        #expect(await settle { kill(pid, 0) != 0 }, "the sign-in still runs")
        #expect(heard.events.count == 1)
        #expect(await signIn.status(of: .claude) == .signedOut)
    }
}
#endif
