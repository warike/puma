import Foundation
import PumaCore
import PumaMocks
@testable import PumaUI
import Testing

@MainActor @Suite struct ConnectTests {
    private let page = URL(string: "https://claude.ai/oauth/authorize") ?? URL(fileURLWithPath: "/")
    private let claudePro = Account(plan: "Claude Pro", isOwnLogin: true)

    private func summaries(_ bench: Bench) -> [(writer: Writer, task: WritingTask)] { bench.writing.tasks.filter { $0.task.instructions.hasPrefix("You write the notes") } }

    @Test func choosingClaudeConnectsItAndTheWaitingNoteGetsItsSummaryAtOnce() async {
        let until = Date().addingTimeInterval(600)
        let signIn = ScriptedSignIn(script: [.claude: [.opened(.pasteCode(page: page, until: until, isRetry: false))]])
        let bench = await Bench(signIn: signIn)
        guard let note = await bench.meet() else { Issue.record("no note"); return }
        #expect(note.summary == nil)
        bench.app.choose(.claude)
        #expect(bench.app.library.settings == .summaries)
        #expect(await bench.settle { bench.app.connections.step(.claude).wantsCode })
        #expect(bench.app.preferences.writer == nil)
        bench.app.connections.paste("pasted-code-0123456789#state-abcd", isAsked: false)
        #expect(signIn.codes == ["pasted-code-0123456789#state-abcd"])
        #expect(await bench.settle { bench.store.all().first?.summary == "The page is ready." })
        #expect(bench.app.preferences.writer == .claude && bench.app.isReady(.claude))
        // One prompt and one material for every writer.
        #expect(summaries(bench).map(\.writer) == [.claude])
        #expect(summaries(bench).first?.task == WritingTask.summary(of: Material.meeting(note, me: "Sam Rivera")))
    }

    @Test func comingBackWithoutACodeOnTheClipboardSendsNothing() async {
        let signIn = ScriptedSignIn(script: [.claude: [.opened(.pasteCode(page: page, until: Date().addingTimeInterval(600), isRetry: false))]])
        let bench = await Bench(signIn: signIn)
        bench.app.connections.connect(.claude)
        #expect(await bench.settle { bench.app.connections.step(.claude).wantsCode })
        bench.app.connections.paste("Buy milk", isAsked: false)
        #expect(signIn.codes.isEmpty && bench.app.connections.step(.claude).wantsCode)
    }

    @Test func alreadySignedInIsConnectedAtOnceAndTheNextCallIsSummarizedByItself() async {
        let bench = await Bench(signIn: ScriptedSignIn(logins: [.chatgpt: .signedIn(Account(plan: "ChatGPT Plus", isOwnLogin: true))]))
        bench.app.connections.connect(.chatgpt)
        #expect(await bench.settle { bench.app.preferences.writer == .chatgpt })
        #expect(bench.signIn.started.isEmpty)
        #expect(await bench.meet() != nil)
        #expect(await bench.settle { bench.store.all().first?.summary == "The page is ready." })
        #expect(summaries(bench).map(\.writer) == [.chatgpt])
    }

    @Test func codexShowsItsCodeAndOpensThePage() async {
        let device = URL(string: "https://auth.openai.com/codex/device") ?? page
        let signIn = ScriptedSignIn(script: [.chatgpt: [.opened(.enterCode(code: "K7QM-4DXF", page: device, until: Date().addingTimeInterval(900)))]])
        let bench = await Bench(signIn: signIn)
        bench.app.connections.connect(.chatgpt)
        #expect(await bench.settle { bench.app.connections.step(.chatgpt).isWaiting })
        #expect(bench.access.links == [device])
        signIn.say(.accepted(Account(isOwnLogin: false)), for: .chatgpt)
        #expect(bench.app.preferences.writer == .chatgpt && bench.app.preferences.connected == [.chatgpt])
    }

    @Test func disconnectOrOffAndNothingIsSentAnyMore() async {
        let bench = await Bench(signIn: ScriptedSignIn(logins: [.chatgpt: .signedIn(Account(isOwnLogin: true))]))
        bench.app.connections.connect(.chatgpt)
        #expect(await bench.settle { bench.app.preferences.writer == .chatgpt })
        bench.app.connections.disconnect(.chatgpt)
        #expect(bench.app.preferences.writer == nil && !bench.app.isReady(.chatgpt))
        _ = await bench.meet()
        bench.app.libraryTalk.ask("What did I promise?")
        try? await Task.sleep(for: .milliseconds(50))
        #expect(bench.writing.tasks.isEmpty)
        #expect(bench.signIn.started.isEmpty)
    }

    @Test func connectedButNotChosenSendsNothing() async {
        let bench = await Bench(signIn: ScriptedSignIn(logins: [.chatgpt: .signedIn(Account(isOwnLogin: true))]))
        bench.app.connections.connect(.chatgpt)
        #expect(await bench.settle { bench.app.preferences.writer == .chatgpt })
        bench.app.choose(.mac)
        #expect(bench.app.connections.isConnected(.chatgpt))
        _ = await bench.meet()
        #expect(await bench.settle { bench.store.all().first?.summary != nil })
        bench.app.libraryTalk.ask("What did I promise?")
        #expect(await bench.settle { !bench.app.libraryTalk.answer.isEmpty })
        #expect(bench.writing.tasks.map(\.writer) == [.mac, .mac])
    }

    @Test func aQuestionGoesToTheSameWriterOnTheSamePath() async {
        let bench = await Bench(signIn: ScriptedSignIn(logins: [.chatgpt: .signedIn(Account(isOwnLogin: true))]))
        bench.app.connections.connect(.chatgpt)
        #expect(await bench.settle { bench.app.preferences.writer == .chatgpt })
        bench.app.libraryTalk.ask("What did I promise?")
        #expect(await bench.settle { bench.app.libraryTalk.answer.contains("Anna") })
        #expect(bench.writing.tasks.last?.writer == .chatgpt)
        #expect(bench.writing.tasks.last?.task == WritingTask.answer(to: "What did I promise?", from: Material.allMeetings(bench.app.notes.saved)))
    }

    @Test func aWriterThatFailsSaysWhyAndTheNoteStays() async {
        let bench = await Bench()
        bench.app.preferences.choose(.claude)
        bench.writing.fail(saying: "Claude Code stopped before it finished. Try again.")
        guard let note = await bench.meet() else { Issue.record("no note"); return }
        #expect(await bench.settle { bench.app.after.troubles[note.id] != nil })
        #expect(bench.app.meeting.trouble == "Claude Code stopped before it finished. Try again.")
        #expect(bench.store.all().first?.text == note.text)
        bench.writing.fail(saying: nil)
        bench.app.after.summarize(note.id)
        #expect(await bench.settle { bench.store.all().first?.summary == "The page is ready." })
    }

    @Test func aMissingToolOffersItsOfficialPage() async {
        let bench = await Bench(signIn: ScriptedSignIn(logins: [.chatgpt: .missingTool]))
        bench.app.connections.connect(.chatgpt)
        #expect(await bench.settle { bench.app.connections.step(.chatgpt) == .failed(.missingTool) })
        bench.app.connections.getTool(.chatgpt)
        #expect(bench.access.links == [Provider.chatgpt.install])
    }

    @Test func aSignInLeftWaitingStopsAtItsEnd() async {
        let signIn = ScriptedSignIn(script: [.claude: [.opened(.pasteCode(page: page, until: Date().addingTimeInterval(0.05), isRetry: false))]])
        let bench = await Bench(signIn: signIn)
        bench.app.connections.connect(.claude)
        #expect(await bench.settle { bench.app.connections.step(.claude) == .failed(.tookTooLong) })
        #expect(signIn.cancelled.contains(.claude))
        #expect(bench.app.preferences.writer == nil)
    }

    @Test func offDuringASignInKeepsItOff() async {
        let signIn = ScriptedSignIn(script: [.claude: [.opened(.pasteCode(page: page, until: Date().addingTimeInterval(600), isRetry: false))]])
        let bench = await Bench(signIn: signIn)
        bench.app.choose(.claude)
        #expect(await bench.settle { bench.app.connections.step(.claude).isWaiting })
        bench.app.choose(nil)
        signIn.say(.accepted(claudePro), for: .claude)
        #expect(bench.app.preferences.writer == nil && bench.app.connections.step(.claude) == .cancelled)
        _ = await bench.meet()
        #expect(bench.writing.tasks.isEmpty)
    }

    @Test func onlyTheLastSignInAskedForBecomesTheWriter() async {
        let until = Date().addingTimeInterval(600), device = URL(string: "https://auth.openai.com/codex/device") ?? page
        let signIn = ScriptedSignIn(script: [.claude: [.opened(.pasteCode(page: page, until: until, isRetry: false))],
                                             .chatgpt: [.opened(.enterCode(code: "K7QM-4DXF", page: device, until: until))]])
        let bench = await Bench(signIn: signIn)
        guard let note = await bench.meet() else { Issue.record("no note"); return }
        bench.app.choose(.claude)
        #expect(await bench.settle { bench.app.connections.step(.claude).isWaiting })
        bench.app.choose(.chatgpt)
        #expect(await bench.settle { bench.app.connections.step(.chatgpt).isWaiting })
        #expect(bench.app.connections.step(.claude) == .cancelled)
        signIn.say(.accepted(claudePro), for: .claude)
        #expect(bench.app.preferences.writer == nil)
        signIn.say(.accepted(Account(isOwnLogin: false)), for: .chatgpt)
        #expect(await bench.settle { bench.store.all().first { $0.id == note.id }?.summary != nil })
        #expect(summaries(bench).map(\.writer) == [.chatgpt])
    }

    @Test func aCommandLineThatShowsNoPageStops() async {
        let bench = await Bench(signIn: ScriptedSignIn())
        bench.app.connections.openingPatience = .milliseconds(50)
        bench.app.connections.connect(.claude)
        #expect(await bench.settle { bench.app.connections.step(.claude) == .failed(.tookTooLong) })
        #expect(bench.signIn.cancelled == [.claude])
    }

    @Test func cancelStopsTheSignIn() async {
        let signIn = ScriptedSignIn(script: [.claude: [.opened(.pasteCode(page: page, until: Date().addingTimeInterval(600), isRetry: false))]])
        let bench = await Bench(signIn: signIn)
        bench.app.connections.connect(.claude)
        #expect(await bench.settle { bench.app.connections.step(.claude).isWaiting })
        bench.app.connections.cancel(.claude)
        #expect(bench.app.connections.step(.claude) == .cancelled && signIn.cancelled == [.claude])
    }

    @Test func choosingClaudeBeforeConnectKeepsWorking() {
        let suite = "tech.warike.puma.tests.\(UUID().uuidString)", store = UserDefaults(suiteName: suite) ?? .standard
        defer { store.removePersistentDomain(forName: suite) }
        store.set("claude", forKey: "brain")
        #expect(Preferences(store: store).connected == [.claude])
        store.set("someone", forKey: "brain")
        #expect(Preferences(store: store).writer == nil)
        Preferences(store: store).choose(.chatgpt)
        #expect(Preferences(store: store).writer == .chatgpt)
    }
}
