import Foundation
import Observation
import PumaCore

/// Signing in to Claude and ChatGPT, through their own command lines. Puma holds no key: only whether the person connected.
@MainActor @Observable public final class ConnectionsModel {
    public private(set) var steps: [Provider: SignIn] = [:]
    /// Connected: it writes when it is chosen. Disconnected: it sends nothing any more.
    @ObservationIgnored var onConnect: @MainActor (Provider) -> Void = { _ in }
    @ObservationIgnored var onDisconnect: @MainActor (Provider) -> Void = { _ in }
    /// The look or the end each sign-in waits for; a test awaits it.
    @ObservationIgnored private(set) var deadlines: [Provider: Task<Void, Never>] = [:]
    @ObservationIgnored private var asking: Set<Provider> = []
    /// How many times the person pressed Connect or Disconnect: a look asked before the last press is out of date.
    @ObservationIgnored private var presses: [Provider: Int] = [:]
    /// How long the command line may take to show its page before the sign-in stops.
    @ObservationIgnored var openingPatience: Duration = .seconds(60)

    private let tool: any SignInTool
    private let preferences: Preferences
    private let access: any MacAccess
    private let now: () -> Date

    init(tool: any SignInTool, preferences: Preferences, access: any MacAccess, now: @escaping () -> Date = Date.init) {
        self.tool = tool
        self.preferences = preferences
        self.access = access
        self.now = now
    }

    public func step(_ provider: Provider) -> SignIn { steps[provider] ?? .idle }

    public func isConnected(_ provider: Provider) -> Bool { preferences.connected.contains(provider) && step(provider).isSignedIn }

    /// Asks each command line the person connected whether it is still signed in.
    public func refresh() {
        for provider in preferences.connected where !step(provider).isRunning && !asking.contains(provider) {
            asking.insert(provider)
            let asked = presses[provider, default: 0]
            Task {
                let login = await tool.status(of: provider)
                asking.remove(provider)
                // Connect or Disconnect was pressed while it asked: the card stays as that left it.
                if !step(provider).isRunning, asked == presses[provider, default: 0] { handle(.found(login), for: provider) }
            }
        }
    }

    /// Connect, Try again, Start again and Get a new code: a login there already connects at once.
    public func connect(_ provider: Provider) {
        guard !step(provider).isRunning else { return }
        presses[provider, default: 0] += 1
        // One sign-in at a time: the last one asked for is the one that becomes the writer.
        for other in Provider.allCases where other != provider { cancel(other) }
        handle(.connect, for: provider)
        Task {
            let login = await tool.status(of: provider)
            guard step(provider) == .checking else { return }
            handle(.found(login), for: provider)
            if step(provider) == .opening { tool.start(provider) { [weak self] in self?.handle($0, for: provider) } }
        }
    }

    /// What the person copied on Claude's page. Paste takes it as it is; coming back takes it only when it looks like the code.
    public func paste(_ text: String?, isAsked: Bool) {
        guard step(.claude).wantsCode, let text = text?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty,
              let code = isAsked ? text : SignInCode.find(in: text) else { return }
        handle(.pasted, for: .claude)
        // A code pasted after the end of the wait is not sent: the sign-in has stopped.
        if case .checkingCode = step(.claude) { tool.send(code: code, to: .claude) }
    }

    public func cancel(_ provider: Provider) {
        handle(.cancel, for: provider)
    }

    /// Puma stops using it. The person stays signed in to the command line: Puma never signs anyone out.
    public func disconnect(_ provider: Provider) {
        presses[provider, default: 0] += 1
        preferences.disconnect(provider)
        handle(.disconnect, for: provider)
        onDisconnect(provider)
    }

    public func getTool(_ provider: Provider) { access.open(provider.install) }

    public func openPage(_ provider: Provider) {
        if case .waiting(let waiting) = step(provider) { access.open(waiting.page) }
    }

    private func handle(_ event: SignInEvent, for provider: Provider) {
        let before = step(provider), after = before.next(event, at: now())
        // A deadline that came before the end the clock reads (it was set back) looks again later.
        guard after != before || (event == .look && after.isRunning) else { return }
        steps[provider] = after
        deadlines[provider]?.cancel()
        switch after {
        case .waiting(let waiting), .checkingCode(let waiting):
            if case .enterCode = waiting, !before.isWaiting { access.open(waiting.page) }
            deadlines[provider] = later(.seconds(max(waiting.until.timeIntervalSince(now()), 0))) { [weak self] in self?.handle(.look, for: provider) }
        case .opening:
            deadlines[provider] = later(openingPatience) { [weak self] in self?.handle(.expired, for: provider) }
        case .signedIn where before.isRunning:
            preferences.connect(provider)
            onConnect(provider)
        case .failed, .cancelled: tool.cancel(provider)
        default: break
        }
    }
}
