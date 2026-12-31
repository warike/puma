import Foundation

/// The provider's own command line on this Mac, for signing in. Puma keeps no key of its own: the command line does.
@MainActor public protocol SignInTool: AnyObject {
    /// What the command line knows of a login, without starting one. Asked when Settings shows, never polled.
    func status(of provider: Provider) async -> Login
    /// Starts the command line's own sign-in. `onEvent` hears what it says until it ends.
    func start(_ provider: Provider, onEvent: @escaping @MainActor (SignInEvent) -> Void)
    /// Hands the code the person brought back to the command line that waits for it. Nothing keeps it.
    func send(code: String, to provider: Provider)
    func cancel(_ provider: Provider)
}
