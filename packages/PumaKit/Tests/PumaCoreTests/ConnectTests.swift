import Foundation
import PumaCore
import Testing

@Suite struct SignInTests {
    private let now = Date(timeIntervalSinceReferenceDate: 1_000)
    private let page = URL(string: "https://claude.ai/oauth/authorize") ?? URL(fileURLWithPath: "/")
    private var paste: SignIn.Waiting { .pasteCode(page: page, until: now.addingTimeInterval(600), isRetry: false) }
    private let account = Account(plan: "Claude Pro", isOwnLogin: true)

    private func walk(_ events: [SignInEvent], from start: SignIn = .idle, at time: Date? = nil) -> SignIn {
        events.reduce(start) { $0.next($1, at: time ?? now) }
    }

    @Test func connectAsksTheCommandLineFirst() {
        #expect(walk([.connect]) == .checking)
        #expect(walk([.connect, .found(.signedIn(account))]) == .signedIn(account))
        #expect(walk([.connect, .found(.missingTool)]) == .failed(.missingTool))
        #expect(walk([.connect, .found(.signedOut)]) == .opening)
    }

    @Test func aPastedCodeIsCheckedAndAWrongOneAskedAgain() {
        let waiting = walk([.connect, .found(.signedOut), .opened(paste)])
        #expect(waiting == .waiting(paste) && waiting.wantsCode)
        #expect(walk([.pasted], from: waiting) == .checkingCode(paste))
        guard case .waiting(.pasteCode(_, _, true)) = walk([.pasted, .rejected], from: waiting) else { return #expect(Bool(false), "no second try") }
        #expect(walk([.pasted, .accepted(account)], from: waiting) == .signedIn(account))
    }

    @Test func aCodeToTypeIsShownUntilItExpires() {
        let code = SignIn.Waiting.enterCode(code: "K7QM-4DXF", page: page, until: now.addingTimeInterval(900))
        let waiting = walk([.connect, .found(.signedOut), .opened(code)])
        #expect(waiting == .waiting(code) && !waiting.wantsCode)
        #expect(walk([.pasted], from: waiting) == waiting)
        #expect(walk([.look], from: waiting, at: now.addingTimeInterval(899)) == waiting)
        #expect(walk([.look], from: waiting, at: now.addingTimeInterval(901)) == .failed(.tookTooLong))
        #expect(walk([.expired], from: waiting) == .failed(.tookTooLong))
    }

    @Test func aToolGoneBeforeItsSignInStartsIsSaidMissing() {
        #expect(walk([.found(.missingTool)], from: .opening) == .failed(.missingTool))
    }

    @Test func everyRunningStepCanFailOrBeCancelled() {
        for step in [SignIn.checking, .opening, .waiting(paste), .checkingCode(paste)] {
            #expect(step.isRunning)
            #expect(walk([.cancel], from: step) == .cancelled)
            #expect(walk([.unreachable], from: step) == .failed(.noNetwork))
            #expect(walk([.refused("It stopped.")], from: step) == .failed(.refused("It stopped.")))
        }
        #expect(walk([.cancel]) == .idle)
        #expect(walk([.unreachable], from: .signedIn(account)) == .signedIn(account))
    }

    @Test func aFailedOrCancelledSignInStartsAgain() {
        #expect(walk([.connect], from: .failed(.noNetwork)) == .checking)
        #expect(walk([.connect], from: .cancelled) == .checking)
        #expect(walk([.connect], from: .waiting(paste)) == .waiting(paste))
    }

    @Test func disconnectingLeavesItIdleAndSigningOutElsewhereSaysSo() {
        #expect(walk([.disconnect], from: .signedIn(account)) == .idle)
        #expect(walk([.found(.signedOut)], from: .signedIn(account)) == .failed(.signedOut))
        #expect(walk([.found(.signedOut)]) == .failed(.signedOut))
        #expect(walk([.connect, .found(.signedOut)], from: .failed(.signedOut)) == .opening)
        #expect(walk([.found(.signedIn(account))]) == .signedIn(account))
    }

    @Test func onlyAClaudeCodeIsTakenFromTheClipboard() {
        #expect(SignInCode.find(in: " t5Kq2abcdefghijkrP8z#state-7Gh3xyz\n") == "t5Kq2abcdefghijkrP8z#state-7Gh3xyz")
        #expect(SignInCode.find(in: "Meet at three, room 4#2") == nil)
        #expect(SignInCode.find(in: nil) == nil)
    }
}

@Suite struct CardWordsTests {
    @Test func eachTroubleSaysWhatToDoNext() {
        let missing = CardWords(.chatgpt, .failed(.missingTool), isChosen: false)
        #expect(missing.status == "Codex is not on this Mac" && missing.isTrouble)
        #expect(missing.actions.first == .getTool("Get Codex"))
        #expect(CardWords(.chatgpt, .failed(.tookTooLong), isChosen: false).actions == [.connect("Get a new code")])
        #expect(CardWords(.claude, .failed(.tookTooLong), isChosen: false).actions == [.connect("Start again")])
        #expect(CardWords(.claude, .failed(.noNetwork), isChosen: false).status == "Could not reach Anthropic")
    }

    @Test func aCardSaysWhereMeetingsGoBeforeItIsConnected() {
        #expect(CardWords(.chatgpt, .idle, isChosen: false).status == "Meetings go to OpenAI, through Codex")
        #expect(Provider.chatgpt.sent.hasSuffix("their words, titles, guests and notes"))
        #expect(CardWords(.claude, .idle, isChosen: false).actions == [.connect("Connect")])
    }

    @Test func connectedButNotChosenOffersToUseIt() {
        let account = Account(plan: "Claude Pro", isOwnLogin: true)
        #expect(CardWords(.claude, .signedIn(account), isChosen: false).actions == [.use, .disconnect])
        #expect(CardWords(.claude, .signedIn(account), isChosen: true).actions == [.disconnect])
        #expect(CardWords(.claude, .signedIn(account), isChosen: true).status == "Connected · Claude Pro, signed in on this Mac")
    }

    @Test func aWriterKeepsItsStoredName() {
        #expect(Writer(rawValue: "chatgpt") == .chatgpt)
        #expect(Writer(rawValue: "claude")?.provider == .claude)
        #expect(Writer(rawValue: "someone") == nil)
        #expect(Writer.mac.provider == nil)
    }
}
