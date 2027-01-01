import Foundation
import PumaCore

/// The Mac's app, on the iPhone and the iPad: the same models, with the keyboard's line and the phone's own writer.
@MainActor public final class PhoneApp {
    public let app: AppModel
    public let keyboard: KeyboardBridge
    private var beating: Task<Void, Never>?

    public init(app: AppModel, line: any KeyboardLine) {
        self.app = app
        keyboard = KeyboardBridge(app: app, line: line)
    }

    /// The phone's own model writes titles and summaries when it is there: a fresh phone has chosen none.
    public func start() {
        guard beating == nil else { return }
        if !app.preferences.hasChosenWriter, app.services.writing.isReady(.mac) { app.preferences.choose(.mac) }
        beating = every(Link.beat) { [weak self] in self?.keyboard.beat() }
    }

    isolated deinit { beating?.cancel() }
}
