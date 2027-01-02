import Foundation
import Observation
import PumaCore

/// The first start on the iPhone and the iPad (`Onboarding`): the step on show, moved in one place, and the words typed
/// in the try. The step is kept in the store it is given, so a restart in the middle comes back on it; once finished it
/// never shows again.
@MainActor @Observable public final class WelcomeModel {
    public private(set) var step: Onboarding
    /// What the Puma keyboard put in the try's field.
    public private(set) var tried = ""
    @ObservationIgnored private let store: UserDefaults
    @ObservationIgnored private let access: any MacAccess
    @ObservationIgnored private let heardLately: @MainActor () -> Bool
    /// Asks for the microphone, from the first step's button; a test awaits it.
    @ObservationIgnored private(set) var asking: Task<Void, Never>?

    private static let finishedKey = "welcomeFinished", stepKey = "welcomeStep"

    /// `heardLately`: the Puma keyboard talked to Puma lately, so it is added and has Full Access.
    public init(store: UserDefaults, access: any MacAccess, heardLately: @escaping @MainActor () -> Bool) {
        self.store = store
        self.access = access
        self.heardLately = heardLately
        let stored = store.bool(forKey: Self.finishedKey) ? .finished : store.string(forKey: Self.stepKey).flatMap(Onboarding.init)
        step = Onboarding.resume(stored, microphone: access.microphone, keyboardHeardLately: heardLately())
    }

    isolated deinit { asking?.cancel() }

    /// The step's one wide button: the microphone is asked for, or Settings open where the person turns the keyboard
    /// on; then the next step. Done finishes.
    public func go() {
        switch step {
        case .microphone:
            guard asking == nil else { return }
            if access.microphone == .denied { access.open(.microphone) }
            asking = Task { [weak self, access] in
                if access.microphone == .notAsked { _ = await access.askForMicrophone() }
                guard let self else { return }
                asking = nil
                // Only from the step that asked: a Skip that came first has moved on already.
                if step == .microphone { move(.next) }
            }
        case .keyboard, .fullAccess:
            // On the phone every pane is Puma's own page in Settings, where its keyboard and Full Access are turned on.
            access.open(.microphone)
            move(.next)
        case .tryIt: move(.finish)
        case .finished: break
        }
    }

    public func skip() { move(.skip) }

    /// Puma came to the front again, as from Settings: a keyboard heard lately passes the keyboard's steps.
    public func look() {
        guard [.keyboard, .fullAccess].contains(step), heardLately() else { return }
        move(.keyboardHeard)
    }

    public func type(_ words: String) { tried = words }

    private func move(_ move: Onboarding.Move) {
        guard let next = step.after(move) else { return }
        step = next
        store.set(next.rawValue, forKey: Self.stepKey)
        if next == .finished { store.set(true, forKey: Self.finishedKey) }
    }
}
