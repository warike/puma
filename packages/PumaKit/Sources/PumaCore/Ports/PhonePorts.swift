import Foundation

/// The app's end of the line to the Puma keyboard.
@MainActor public protocol KeyboardLine: AnyObject {
    /// The keyboard's latest ask, read again on each beat.
    var lastAsk: KeyboardAsk? { get }
    func listen(_ onAsk: @escaping @MainActor (KeyboardAsk) -> Void)
    func answer(_ answer: AppAnswer)
    /// What the app last said.
    var lastAnswer: AppAnswer? { get }
    /// The dictation whose text is on its way: only its keyboard gets it. The app's `KeyboardBridge` alone writes it.
    var finishing: UUID? { get set }
}

/// The keyboard's end of the line to the app.
@MainActor public protocol AppLink: AnyObject {
    var line: AppLine? { get }
    func listen(_ onLine: @escaping @MainActor (AppLine) -> Void)
    func ask(_ ask: KeyboardAsk)
    /// Opens Puma, to start listening.
    func open()
    /// The keyboard went away: no more calls from `listen` until it listens again.
    func stopListening()
}
