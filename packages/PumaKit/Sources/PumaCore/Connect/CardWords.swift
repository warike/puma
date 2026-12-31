import Foundation

/// What the card of a provider says in each step of its sign-in, and what it offers to do next.
public struct CardWords: Sendable, Equatable {
    public enum Action: Sendable, Equatable, Identifiable {
        case connect(String), getTool(String), cancel, disconnect, use

        /// A card has each at most once.
        public var id: String {
            switch self {
            case .connect: "connect"
            case .getTool: "get"
            case .cancel: "cancel"
            case .disconnect: "disconnect"
            case .use: "use"
            }
        }
    }

    /// One thing to do on the provider's page.
    public struct Step: Sendable, Identifiable {
        public let id: Int
        public let text: String
    }

    /// Under the name: where it stands.
    public let status: String
    public let isTrouble: Bool
    /// The longer text under the card's top, when there is one.
    public let about: String?
    public let actions: [Action]

    public init(_ provider: Provider, _ step: SignIn, isChosen: Bool) {
        let tool = provider.tool
        switch step {
        case .idle, .cancelled:
            self.init(step == .idle ? "Not connected" : "Cancelled", about: "\(provider.sent).", [.connect("Connect")])
        case .checking: self.init("Checking…", [.cancel])
        case .opening: self.init("Opening \(provider.site)…", [.cancel])
        case .waiting(.pasteCode(_, _, true)): self.init("Wrong code", isTrouble: true, about: "That code did not work. Copy it again from the page; codes work once.", [.cancel])
        case .waiting(.pasteCode): self.init("Waiting for you on \(provider.site)", [.cancel])
        case .waiting(.enterCode(_, _, let until)):
            let minutes = Int((until.timeIntervalSinceNow / 60).rounded())
            self.init("Waiting for you on \(provider.site)", about: minutes > 0 ? "The code works for \(minutes) minutes." : nil, [.cancel])
        case .checkingCode: self.init("Checking the code…", [.cancel])
        case .signedIn(let account):
            let plan = [account.plan, account.isOwnLogin ? "signed in on this Mac" : nil].compactMap(\.self).joined(separator: ", ")
            self.init(plan.isEmpty ? "Connected" : "Connected · \(plan)", about: isChosen ? nil : "Connected, but it writes nothing until you choose it.",
                      isChosen ? [.disconnect] : [.use, .disconnect])
        case .failed(.missingTool):
            self.init("\(tool) is missing", isTrouble: true, about: "\(tool) is not on this Mac. Puma signs in through it, so it needs it first. "
                      + "Get it opens the official page; come back and press Connect.", [.getTool("Get \(tool)"), .connect("Connect")])
        case .failed(.noNetwork):
            self.init("No connection", isTrouble: true, about: "Puma could not reach \(provider.company). Check the network and try again; nothing was saved.",
                      [.connect("Try again")])
        case .failed(.tookTooLong) where provider == .chatgpt:
            self.init("Code expired", isTrouble: true, about: "The code expired before it was entered. Nothing was saved.", [.connect("Get a new code")])
        case .failed(.tookTooLong):
            self.init("Took too long", isTrouble: true, about: "The sign-in waited too long and stopped. Nothing was saved.", [.connect("Start again")])
        case .failed(.signedOut):
            self.init("Signed out", isTrouble: true, about: "\(tool) on this Mac is signed out, so \(provider.name) writes nothing. Press Connect to sign in again.",
                      [.connect("Connect")])
        case .failed(.refused(let why)): self.init("Not connected", isTrouble: true, about: why, [.connect("Try again")])
        }
    }

    private init(_ status: String, isTrouble: Bool = false, about: String? = nil, _ actions: [Action]) {
        self.status = status
        self.isTrouble = isTrouble
        self.about = about
        self.actions = actions
    }

    /// The steps on the provider's page, numbered.
    public static func steps(_ provider: Provider, _ waiting: SignIn.Waiting) -> [Step] {
        let texts = switch waiting {
        case .pasteCode: ["Sign in on \(provider.site)", "Copy the code it shows, if it shows one", "Come back here: Puma fills it in"]
        case .enterCode: ["Sign in on \(provider.site)", "Enter this code there", "Puma sees it finish"]
        }
        return texts.enumerated().map { Step(id: $0.offset + 1, text: "\($0.offset + 1). \($0.element)") }
    }
}
