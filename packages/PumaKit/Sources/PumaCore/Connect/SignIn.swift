import Foundation

/// Where a sign-in to a provider stands. Each case carries only what that step has, so a step that cannot be is not written:
/// there is no check without a code to check, and no wait without a page and an end.
public enum SignIn: Sendable, Equatable {
    /// Not connected, and nothing runs.
    case idle
    /// The command line is asked what it knows: there may be a login already.
    case checking
    /// The command line starts its own sign-in and opens the provider's page.
    case opening
    case waiting(Waiting)
    /// The code the person brought back is with the command line.
    case checkingCode(Waiting)
    case signedIn(Account)
    case failed(Failure)
    case cancelled

    /// What the person does on the provider's page.
    public enum Waiting: Sendable, Equatable {
        /// The page shows a code to bring back here. `isRetry`: the last one did not work.
        case pasteCode(page: URL, until: Date, isRetry: Bool)
        /// The person types this code on the page, and the command line sees it finish.
        case enterCode(code: String, page: URL, until: Date)

        public var page: URL {
            switch self {
            case .pasteCode(let page, _, _), .enterCode(_, let page, _): page
            }
        }

        /// When the command line stops waiting.
        public var until: Date {
            switch self {
            case .pasteCode(_, let until, _), .enterCode(_, _, let until): until
            }
        }
    }

    public enum Failure: Sendable, Equatable {
        /// The command line is not on this Mac.
        case missingTool
        case noNetwork
        /// The wait, or the code, ran out before the person finished.
        case tookTooLong
        /// It was connected, and its command line on this Mac is signed out now.
        case signedOut
        /// The command line stopped, and said why.
        case refused(String)
    }

    /// A sign-in that runs: Cancel stops it.
    public var isRunning: Bool {
        switch self {
        case .checking, .opening, .waiting, .checkingCode: true
        case .idle, .signedIn, .failed, .cancelled: false
        }
    }

    public var isSignedIn: Bool {
        if case .signedIn = self { true } else { false }
    }

    /// The person is on the provider's page.
    public var isWaiting: Bool {
        if case .waiting = self { true } else { false }
    }

    /// Waits for a code to be pasted.
    public var wantsCode: Bool {
        if case .waiting(.pasteCode) = self { true } else { false }
    }

    /// Every rule of the sign-in. An event that means nothing in this step leaves it as it is.
    public func next(_ event: SignInEvent, at now: Date) -> SignIn {
        switch (self, event) {
        case (.idle, .connect), (.failed, .connect), (.cancelled, .connect): .checking
        case (.checking, .found(.signedOut)): .opening
        case (.opening, .found(.missingTool)): .failed(.missingTool)
        case (_, .found(let login)) where !isRunning || self == .checking: Self.resting(login, from: self)
        case (.opening, .opened(let waiting)), (.waiting, .opened(let waiting)): now < waiting.until ? .waiting(waiting) : .failed(.tookTooLong)
        case (.waiting(.pasteCode(let page, let until, _)), .pasted):
            now < until ? .checkingCode(.pasteCode(page: page, until: until, isRetry: false)) : .failed(.tookTooLong)
        case (.checkingCode(.pasteCode(let page, let until, _)), .rejected):
            now < until ? .waiting(.pasteCode(page: page, until: until, isRetry: true)) : .failed(.tookTooLong)
        case (.waiting(let waiting), .look), (.checkingCode(let waiting), .look): now < waiting.until ? self : .failed(.tookTooLong)
        case (.opening, .accepted(let account)), (.waiting, .accepted(let account)), (.checkingCode, .accepted(let account)): .signedIn(account)
        case (_, .unreachable) where isRunning: .failed(.noNetwork)
        case (_, .expired) where isRunning: .failed(.tookTooLong)
        case (_, .refused(let why)) where isRunning: .failed(.refused(why))
        case (_, .cancel) where isRunning: .cancelled
        case (.signedIn, .disconnect): .idle
        default: self
        }
    }

    /// What a look at a command line the person connected shows, while nothing runs.
    private static func resting(_ login: Login, from step: SignIn) -> SignIn {
        switch login {
        case .signedIn(let account): .signedIn(account)
        case .missingTool: .failed(.missingTool)
        case .signedOut:
            switch step {
            case .signedIn, .idle, .failed(.missingTool): .failed(.signedOut)
            default: step
            }
        }
    }
}

/// What happens to a sign-in: the person's clicks, and what the command line says.
public enum SignInEvent: Sendable, Equatable {
    /// Connect, Try again, Start again or Get a new code.
    case connect
    /// What the command line knows of a login, without starting one.
    case found(Login)
    /// It started its sign-in: what the person does on the page.
    case opened(SignIn.Waiting)
    /// The person brought a code back.
    case pasted
    /// The code did not work; another one may.
    case rejected
    case accepted(Account)
    case unreachable
    /// The command line says its code ran out.
    case expired
    case refused(String)
    /// Time went by.
    case look
    case cancel
    case disconnect
}

/// What the command line knows of a login.
public enum Login: Sendable, Equatable {
    case missingTool, signedOut
    case signedIn(Account)
}

public struct Account: Sendable, Equatable {
    /// The plan, as the provider names it, when the command line says.
    public let plan: String?
    /// The person's own login to the command line, not Puma's. Puma never signs the person out of it.
    public let isOwnLogin: Bool

    public init(plan: String? = nil, isOwnLogin: Bool) {
        self.plan = plan
        self.isOwnLogin = isOwnLogin
    }
}

/// The code a page shows for the person to bring back, found in what they copied.
public enum SignInCode {
    /// Claude's page shows the code, a `#`, and the state of the sign-in.
    public static func find(in text: String?) -> String? {
        guard let text = text?.trimmingCharacters(in: .whitespacesAndNewlines) else { return nil }
        let parts = text.split(separator: "#", omittingEmptySubsequences: false)
        let isPart = { (part: Substring, least: Int) in part.count >= least && part.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-" || $0 == "_") } }
        return parts.count == 2 && isPart(parts[0], 16) && isPart(parts[1], 8) ? text : nil
    }
}
