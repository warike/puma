import Foundation
@testable import PumaAdapters
import PumaCore
import PumaMocks
import Testing

#if os(macOS)
/// Stand-ins for `claude` and `codex`: they keep what they were given and answer as the file `mode` says.
struct FakeTools {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent("puma-tools-\(UUID().uuidString)")
    var tools: Tools {
        Tools(claude: [folder.appendingPathComponent("claude").path], codex: [folder.appendingPathComponent("codex").path],
              codexHome: folder.appendingPathComponent("puma-home"), ownCodexHome: folder.appendingPathComponent("own-home"))
    }

    private static let claude = #"""
        #!/bin/bash
        here="$(cd "$(dirname "$0")" && pwd)"; mode="$(cat "$here/mode")"
        if [ "$1 $2" = "auth status" ]; then
          if [ -f "$here/claude-in" ]; then echo '{"loggedIn": true, "subscriptionType": "pro"}'; else echo '{"loggedIn": false}'; fi; exit 0
        fi
        if [ "$1 $2" = "auth login" ]; then
          [ "$mode" = offline ] && { echo "Error: getaddrinfo ENOTFOUND claude.ai" >&2; exit 1; }
          echo $$ > "$here/login.pid"
          echo "Opening browser to sign in…"
          echo "If the browser didn't open, visit: https://claude.ai/oauth/authorize?code=true"
          printf "Paste code here if prompted > "
          read -r code
          if [ "$code" = "good-code-0123456789#state-1234" ]; then touch "$here/claude-in"; echo "Login successful."; exit 0; fi
          echo "OAuth error: Invalid code"; exit 1
        fi
        printf '%s\n' "$@" > "$here/args.txt"
        [ "$mode" = early ] && exit 1
        cat > "$here/stdin.txt"
        case "$mode" in
          ok) echo '{"type":"stream_event","event":{"delta":{"text":"# Harbour plan\n"}}}'
              echo '{"type":"stream_event","event":{"delta":{"text":"The lighthouse, the orchard and the ferry."}}}'
              echo '{"type":"result","result":"# Harbour plan\nThe lighthouse, the orchard and the ferry."}' ;;
          signedout) echo '{"type":"result","is_error":true,"result":"Not logged in · Please run /login"}' ;;
          offline) echo '{"type":"result","is_error":true,"result":"API Error: Connection error. fetch failed"}' ;;
          halfway) echo '{"type":"stream_event","event":{"delta":{"text":"# Harb"}}}'; exit 1 ;;
          empty) echo '{"type":"result","result":""}' ;;
        esac
        """#

    private static let codex = #"""
        #!/bin/bash
        here="$(cd "$(dirname "$0")" && pwd)"; mode="$(cat "$here/mode")"
        # A login in the Keychain stands here as the file "in"; one in a file is auth.json. Where Codex looks: what -c says, else
        # its settings, else a file.
        store=file; [ -f "$CODEX_HOME/config.toml" ] && grep -q 'cli_auth_credentials_store = "keyring"' "$CODEX_HOME/config.toml" && store=keyring
        case " $* " in *' cli_auth_credentials_store="keyring" '*) store=keyring ;; *' cli_auth_credentials_store="file" '*) store=file ;; esac
        login=auth.json; [ "$store" = keyring ] && login=in
        if [ "$1 $2" = "login status" ]; then
          # A look that breaks: "breaks-keyring", "breaks-file", "breaks-plain" for one without -c, "breaks-puma" in Puma's home.
          case " $* " in *' -c '*) look=$store ;; *) look=plain ;; esac
          case "$CODEX_HOME" in *puma-home) look=puma ;; esac
          [ -f "$here/breaks-$look" ] && exit 2
          [ -f "$here/hangs-up-$look" ] && kill -HUP $$
          # A look held until the test lets it go, which finishes even when it is told to stop. It says it was asked.
          if [ -f "$here/held-$look" ]; then
            trap '' TERM; touch "$here/asked-$look"
            while [ -d "$here" ] && [ ! -f "$here/go-on" ]; do sleep 0.01; done
          fi
          if [ -f "$CODEX_HOME/$login" ]; then echo "Logged in using ChatGPT"; exit 0; fi; echo "Not logged in"; exit 1
        fi
        if [ "$1 $2" = "login --device-auth" ]; then
          [ "$mode" = offline ] && { echo "Error: failed to request device code: error sending request" >&2; exit 1; }
          echo "Follow these steps to sign in with ChatGPT using device code authorization:"
          echo "1. Open this link in your browser and sign in to your account"
          echo $'   \e[94mhttps://auth.openai.com/codex/device\e[0m'
          echo "2. Enter this one-time code (expires in 15 minutes)"
          echo $'   \e[94mK7QM-4DXF\e[0m'
          sleep 0.3
          [ "$mode" = expired ] && { echo "Error: This device code has expired."; exit 1; }
          touch "$CODEX_HOME/$login"; echo "Successfully logged in"; exit 0
        fi
        printf '%s\n' "$@" > "$here/args.txt"; echo "$CODEX_HOME" > "$here/home.txt"
        [ "$mode" = early ] && exit 1
        cat > "$here/stdin.txt"
        echo '{"type":"thread.started","thread_id":"t1"}'
        # Without its settings, Codex looks only where -c says: each home must be told where its login is.
        [ -f "$CODEX_HOME/$login" ] || mode=signedout
        case "$mode" in
          ok) echo '{"type":"item.updated","item":{"id":"i1","type":"agent_message","text":"# Harbour plan"}}'
              echo '{"type":"item.completed","item":{"id":"i1","type":"agent_message","text":"# Harbour plan\nThe lighthouse, the orchard and the ferry."}}'
              echo '{"type":"turn.completed","usage":{}}' ;;
          signedout) echo '{"type":"turn.failed","error":{"message":"unexpected status 401 Unauthorized"}}' ;;
          offline) echo '{"type":"error","message":"stream disconnected: error sending request"}' ;;
          halfway) exit 1 ;;
          empty) echo '{"type":"turn.completed","usage":{}}' ;;
        esac
        """#

    init(mode: String = "ok", signedIn: Set<String> = []) throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        for (name, script) in [("claude", Self.claude), ("codex", Self.codex)] {
            let file = folder.appendingPathComponent(name)
            try Data(script.utf8).write(to: file)
            try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: file.path)
        }
        for home in ["puma-home", "own-home"] { try FileManager.default.createDirectory(at: folder.appendingPathComponent(home), withIntermediateDirectories: true) }
        try set(mode)
        if signedIn.contains("claude") { try Data().write(to: folder.appendingPathComponent("claude-in")) }
        if signedIn.contains("own-codex") { try Data().write(to: folder.appendingPathComponent("own-home/auth.json")) }
        if signedIn.contains("own-codex-keyring") { try Data().write(to: folder.appendingPathComponent("own-home/in")) }
        if signedIn.contains("puma-codex") { try Data().write(to: folder.appendingPathComponent("puma-home/in")) }
    }

    func set(_ mode: String) throws { try Data(mode.utf8).write(to: folder.appendingPathComponent("mode")) }
    func read(_ name: String) -> String { (try? String(contentsOf: folder.appendingPathComponent(name), encoding: .utf8)) ?? "" }
    /// Waits until the fake writes `name`. False: it did not in 30 s, a limit only to fail by.
    func appears(_ name: String) async -> Bool {
        let file = folder.appendingPathComponent(name).path
        return await settle { FileManager.default.fileExists(atPath: file) }
    }

    func remove() { try? FileManager.default.removeItem(at: folder) }
}

@MainActor @Suite struct WriterTests {
    private let meeting = Material.meeting(InventedMeeting.note(), me: InventedMeeting.speakers[0])

    @Test(arguments: [Writer.claude, .chatgpt]) func theWholeHourArrivesAndTheSummaryStreamsBack(writer: Writer) async throws {
        let fake = try FakeTools(signedIn: ["claude", "own-codex"])
        defer { fake.remove() }
        var shown: [String] = []
        let task = WritingTask.summary(of: meeting)
        let text = try await MacWriting(tools: fake.tools).write(task, with: writer) { shown.append($0) }
        #expect(WrittenSummary(text).title == "Harbour plan")
        #expect(!shown.isEmpty && shown.last.map(text.hasPrefix) == true)
        let arrived = fake.read("stdin.txt")
        #expect(meeting.said.split(separator: " ").count > 10_000)
        for line in [InventedMeeting.first, InventedMeeting.middle, InventedMeeting.last, InventedMeeting.thoughts] + InventedMeeting.speakers {
            #expect(arrived.contains(line), "\(writer) did not get: \(line)")
        }
        #expect(arrived.contains(meeting.text))
        // One prompt for all: Claude gets it as its system prompt, Codex in its one message.
        #expect(writer == .claude ? fake.read("args.txt").contains(task.instructions) : arrived.hasPrefix(task.instructions))
    }

    @Test func claudeGetsNoToolsSettingsOrSession() async throws {
        let fake = try FakeTools(signedIn: ["claude"])
        defer { fake.remove() }
        _ = try await MacWriting(tools: fake.tools).write(.summary(of: Material.Parts(said: "Hi.")), with: .claude) { _ in }
        let arguments = fake.read("args.txt").split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
        #expect(arguments.contains("--strict-mcp-config") && arguments.contains("--no-session-persistence"))
        #expect(arguments[(arguments.firstIndex(of: "--tools") ?? 0) + 1].isEmpty)
    }

    @Test func codexGetsNoToolsFilesSettingsOrSession() async throws {
        let fake = try FakeTools(signedIn: ["own-codex"])
        defer { fake.remove() }
        _ = try await MacWriting(tools: fake.tools).write(.summary(of: Material.Parts(said: "Hi.")), with: .chatgpt) { _ in }
        let arguments = fake.read("args.txt")
        for flag in ["--ephemeral", "--ignore-user-config", "--ignore-rules", "read-only", "shell_tool", "unified_exec"] { #expect(arguments.contains(flag)) }
        #expect(fake.read("home.txt").contains("own-home"))
    }

    @Test func puma_sOwnCodexLoginGoesBeforeThePerson_s() async throws {
        let fake = try FakeTools(signedIn: ["own-codex", "puma-codex"])
        defer { fake.remove() }
        _ = try await MacWriting(tools: fake.tools).write(.summary(of: Material.Parts(said: "Hi.")), with: .chatgpt) { _ in }
        #expect(fake.read("home.txt").contains("puma-home"))
        #expect(fake.read("args.txt").contains(#"cli_auth_credentials_store="keyring""#))
    }

    @Test(arguments: [(["own-codex"], false, "file"), (["own-codex-keyring"], true, "keyring"), (["own-codex", "own-codex-keyring"], true, nil),
                      ([], false, nil), (["own-codex-keyring"], false, nil),
                      (["own-codex", "breaks-keyring"], false, nil), (["own-codex", "breaks-plain"], false, nil),
                      (["own-codex", "breaks-puma"], false, nil), (["own-codex", "hangs-up-puma"], false, nil)] as [([String], Bool, String?)])
    func thePerson_sCodexIsUsedOnlyWithTheOneLoginItsSettingsFind(logins: [String], inKeychain: Bool, store: String?) async throws {
        let fake = try FakeTools(signedIn: Set(logins))
        defer { fake.remove() }
        // A look that cannot say is not a "no": that home is not used.
        for broken in logins where broken.hasPrefix("breaks-") || broken.hasPrefix("hangs-up-") { try Data().write(to: fake.folder.appendingPathComponent(broken)) }
        if inKeychain {
            try Data("cli_auth_credentials_store = \"keyring\"\n".utf8).write(to: fake.folder.appendingPathComponent("own-home/config.toml"))
        }
        // Two logins may be two accounts, and one their settings do not point to is not theirs now: Puma uses neither.
        let found = await fake.tools.signedInCodexHome()
        #expect(found?.store == store)
        #expect(found.map(\.isOwn) ?? true)
    }

    @Test(arguments: [
        ("signedout", "is not signed in. Connect"), ("offline", "could not reach"), ("halfway", "stopped before it finished. Try again."),
        ("empty", "wrote nothing. Try again."), ("early", "stopped before it finished. Try again."),
    ]) func eachTroubleSaysWhy(mode: String, says: String) async throws {
        let fake = try FakeTools(mode: mode, signedIn: ["claude", "own-codex"])
        defer { fake.remove() }
        for writer in [Writer.claude, .chatgpt] {
            do {
                _ = try await MacWriting(tools: fake.tools).write(.summary(of: meeting), with: writer) { _ in }
                Issue.record("\(writer) in \(mode) wrote")
            } catch { #expect(error.localizedDescription.contains(says), "\(writer): \(error.localizedDescription)") }
        }
    }

    @Test func aSummaryStoppedWhileCodexIsAskedSendsNothing() async throws {
        let fake = try FakeTools(signedIn: ["own-codex"])
        defer { fake.remove() }
        try Data().write(to: fake.folder.appendingPathComponent("held-file"))
        let writing = Task { try await MacWriting(tools: fake.tools).write(.summary(of: Material.Parts(said: "Hi.")), with: .chatgpt) { _ in } }
        // Stopped while the login check is asked, which then answers.
        #expect(await fake.appears("asked-file"))
        writing.cancel()
        try Data().write(to: fake.folder.appendingPathComponent("go-on"))
        _ = try? await writing.value
        #expect(fake.read("args.txt").isEmpty, "codex exec ran after the summary was stopped")
    }

    @Test func aLineEndsOnceWhateverItsEndAndWhereverItIsCut() {
        let cutting = Cutting()
        #expect(cutting.add(Array("one\r".utf8)[...]) == ["one"])
        #expect(cutting.add(Array("\ntwo\n\nthr".utf8)[...]) == ["two", ""])
        #expect(cutting.add(Array("ee ✓".utf8).dropLast(1)) == [] && cutting.add(Array("✓".utf8).suffix(1)) == [])
        #expect(cutting.rest() == "three ✓")
    }

    @Test func aCodexNobodySignedInToSendsNothing() async throws {
        let fake = try FakeTools()
        defer { fake.remove() }
        await #expect(throws: WritingError.self) { try await MacWriting(tools: fake.tools).write(.summary(of: Material.Parts(said: "Hi.")), with: .chatgpt) { _ in } }
        #expect(fake.read("stdin.txt").isEmpty)
    }

    @Test func aMissingToolSaysWhereToGetIt() async {
        let none = Tools(claude: [], codex: [], codexHome: URL(fileURLWithPath: "/nowhere"), ownCodexHome: URL(fileURLWithPath: "/nowhere"))
        #expect(!MacWriting(tools: none).isReady(.chatgpt))
        do {
            _ = try await MacWriting(tools: none).write(.summary(of: Material.Parts(said: "Hi.")), with: .claude) { _ in }
            Issue.record("wrote without Claude Code")
        } catch { #expect(error.localizedDescription.contains("Claude Code is not on this Mac")) }
    }
}

/// Every thread the shared pool of the Mac gives (`kern.wq_max_constrained_threads`), each held until `release`.
final class FullPool: @unchecked Sendable {
    private let taken = DispatchSemaphore(value: 0), lock = NSLock()
    /// As many as this Mac allows; none when it cannot say, and then the pool is never full.
    private let threads: Int = {
        var limit: Int32 = 0, size = MemoryLayout<Int32>.size
        return sysctlbyname("kern.wq_max_constrained_threads", &limit, &size, nil, 0) == 0 ? Int(limit) : 0
    }()
    private var started = 0

    init() {
        for _ in 0..<threads {
            DispatchQueue.global().async { [self] in
                lock.withLock { started += 1 }
                taken.wait()
            }
        }
    }

    /// Each block holds its thread. False: they did not in 30 s, a limit only to fail by.
    func isFull() async -> Bool { await settle { lock.withLock { threads > 0 && started == threads } } }

    func release() { for _ in 0..<threads { taken.signal() } }
}

/// One at a time: two full pools would share its threads, and neither would fill. And alone in the process, as `make test`
/// starts them: a window another test animates needs these threads too, and would wait for them for good.
@MainActor @Suite(.serialized, .enabled(if: ProcessInfo.processInfo.environment["FULL_POOL"] != nil)) struct SharedPoolTests {
    /// Every thread of the shared pool is taken, as while AppKit animates: the summary still gets its words and comes back.
    @Test func aSummaryComesBackWhileTheSharedPoolIsFull() async throws {
        final class Written { var text: String? }
        let fake = try FakeTools(signedIn: ["claude"]), pool = FullPool(), written = Written()
        defer {
            pool.release()
            fake.remove()
        }
        #expect(await pool.isFull(), "the shared pool did not fill: kern.wq_max_constrained_threads")
        let writing = Task { written.text = try await MacWriting(tools: fake.tools).write(.summary(of: Material.Parts(said: "Hi.")), with: .claude) { _ in } }
        defer { writing.cancel() }
        #expect(await settle(within: .seconds(10)) { written.text != nil }, "the summary waited for a free thread of the shared pool")
        #expect(written.text.map { WrittenSummary($0).title } == "Harbour plan")
    }

    /// A look that does not end is stopped when its patience runs out, even when the shared pool is full.
    @Test func patienceRunsOutWhileTheSharedPoolIsFull() async {
        final class Ended { var status: Int32? }
        let pool = FullPool(), ended = Ended()
        defer { pool.release() }
        #expect(await pool.isFull(), "the shared pool did not fill: kern.wq_max_constrained_threads")
        let looking = Task { ended.status = await ToolRun.output("/bin/sleep", ["600"], [:], patience: 0.1).status }
        defer { looking.cancel() }
        #expect(await settle(within: .seconds(10)) { ended.status != nil }, "patience waited for a free thread of the shared pool")
        #expect(ended.status == -1)
    }
}
#endif

@Suite struct AppleWriterTests {
    @Test func aLongMeetingIsCutBetweenLines() {
        let pieces = AppleWriter.pieces(of: "aaaa\nbbbb\n\ncccccccccccc", size: 9)
        #expect(pieces == ["aaaa\nbbbb\n", "ccccccccc\n", "ccc\n"])
    }

    @Test func everyPieceOfTheHourIsReadAndNoneIsLost() async throws {
        let meeting = Material.meeting(InventedMeeting.note(), me: InventedMeeting.speakers[0])
        var read: [String] = []
        let short = try await AppleWriter.shorter(meeting, within: AppleWriter.limit) { piece in
            read.append(piece)
            return "note \(read.count)"
        }.text
        let pieces = read.joined()
        for line in [InventedMeeting.first, InventedMeeting.middle, InventedMeeting.last] { #expect(pieces.contains(line)) }
        #expect(meeting.said.split(separator: "\n").filter { $0.contains(": ") }.allSatisfy { pieces.contains($0) })
        #expect((1...read.count).allSatisfy { short.contains("note \($0)\n") || short.hasSuffix("note \($0)") })
        #expect(short.contains(InventedMeeting.thoughts) && short.contains("Invited: \(InventedMeeting.speakers.joined(separator: ", "))"))
        #expect(short.count < 7_000)
    }

    @Test func notesThatSayTranscriptAreKeptWhole() async throws {
        var note = InventedMeeting.note()
        note.thoughts = "Read the Transcript (draft) from last week\nPoint two of my own"
        let meeting = Material.meeting(note, me: InventedMeeting.speakers[0])
        let short = try await AppleWriter.shorter(meeting, within: AppleWriter.limit) { _ in "boiled" }.text
        #expect(short.contains("Read the Transcript (draft) from last week\nPoint two of my own"))
        #expect(short.hasPrefix(meeting.known + "\n") && short.count < 7_000)
    }

    @Test func whatAlwaysStaysTooLongIsSaidAtOnce() async throws {
        var note = InventedMeeting.note(), boiled = 0
        note.thoughts = String(repeating: "my own line\n", count: 800)
        await #expect(throws: WritingError.self) {
            try await AppleWriter.shorter(Material.meeting(note, me: InventedMeeting.speakers[0]), within: AppleWriter.limit) { _ in
                boiled += 1
                return "boiled"
            }
        }
        #expect(boiled == 0)
    }

    #if os(macOS)
    @Test func aTroubleWithoutWordsSaysItStopped() {
        #expect(Trouble.said(.claude, " ").errorDescription == Trouble.stopped(.claude).errorDescription)
    }
    #endif

    @Test func whatCannotBeBoiledDownIsSaid() async {
        await #expect(throws: WritingError.self) { try await AppleWriter.shorter(Material.Parts(said: String(repeating: "word ", count: 3_000)), within: AppleWriter.limit) { $0 } }
    }

    #if os(macOS)
    @Test func thisMacAnswersForItself() { #expect(MacWriting().isReady(.mac) == AppleWriter.isReady) }
    #endif
}
