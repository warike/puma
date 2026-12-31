import Foundation

/// What the card of a provider says in each step of its sign-in, on one line, and what it offers to do next.
public struct CardWords: Sendable, Equatable {
    /// Where a writer stands while the person has nothing to do.
    public enum Sign: Sendable { case about, connected, inUse, off }

    public enum Action: Sendable, Equatable, Identifiable {
        case connect(String), getTool(String), copyCode(String), paste, openPage, cancel, disconnect, use

        /// A card has each at most once.
        public var id: String {
            switch self {
            case .connect: "connect"
            case .getTool: "get"
            case .copyCode: "copy"
            case .paste: "paste"
            case .openPage: "page"
            case .cancel: "cancel"
            case .disconnect: "disconnect"
            case .use: "use"
            }
        }
    }

    /// Under the name: where it stands.
    public let status: String
    public let isTrouble: Bool
    /// Says the same in one sign while there is nothing to do; the words are then its label. Nil: the words show.
    public let sign: Sign?
    public let actions: [Action]

    public init(_ provider: Provider, _ step: SignIn, isChosen: Bool) {
        let tool = provider.tool
        switch step {
        case .idle, .cancelled: self.init("Meetings go to \(provider.company), through \(tool)", sign: .about, [.connect("Connect")])
        case .checking: self.init("Checking…", [.cancel])
        case .opening: self.init("Opening \(provider.site)…", [.cancel])
        case .waiting(.pasteCode(_, _, let isRetry)):
            self.init(isRetry ? "That code did not work. Copy it again" : "Sign in, then copy the code", isTrouble: isRetry, [.paste, .openPage, .cancel])
        case .waiting(.enterCode(let code, _, _)): self.init("Enter \(code) on the page", [.copyCode(code), .openPage, .cancel])
        case .checkingCode: self.init("Checking the code…", [.cancel])
        case .signedIn(let account):
            let plan = [account.plan, account.isOwnLogin ? "signed in on this Mac" : nil].compactMap(\.self).joined(separator: ", ")
            self.init(plan.isEmpty ? "Connected" : "Connected · \(plan)", sign: isChosen ? .inUse : .connected, isChosen ? [.disconnect] : [.use, .disconnect])
        case .failed(.missingTool): self.init("\(tool) is not on this Mac", isTrouble: true, [.getTool("Get \(tool)"), .connect("Connect")])
        case .failed(.noNetwork): self.init("Could not reach \(provider.company)", isTrouble: true, [.connect("Try again")])
        case .failed(.tookTooLong) where provider == .chatgpt: self.init("The code expired", isTrouble: true, [.connect("Get a new code")])
        case .failed(.tookTooLong): self.init("The sign-in took too long", isTrouble: true, [.connect("Start again")])
        case .failed(.signedOut): self.init("\(tool) is signed out on this Mac", isTrouble: true, [.connect("Connect")])
        case .failed(.refused(let why)): self.init(why, isTrouble: true, [.connect("Try again")])
        }
    }

    private init(_ status: String, isTrouble: Bool = false, sign: Sign? = nil, _ actions: [Action]) {
        self.status = status
        self.isTrouble = isTrouble
        self.sign = sign
        self.actions = actions
    }
}
