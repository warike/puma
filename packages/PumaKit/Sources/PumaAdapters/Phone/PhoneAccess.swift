#if os(iOS)
import AVFoundation
import PumaCore
import UIKit

/// What the person allows on the iPhone and the iPad, and the way to the Settings app.
public final class PhoneAccess: MacAccess {
    private let hearsFile: Bool

    /// `hearsFile`: the microphone is a recording, for the simulator, so no one has to allow it.
    public init(hearsFile: Bool = false) { self.hearsFile = hearsFile }

    public var microphone: Permission {
        if hearsFile { return .granted }
        #if targetEnvironment(simulator)
        // The simulator's microphone is the Mac's own: it is never asked for, whatever the launch arguments.
        return .denied
        #else
        switch AVAudioApplication.shared.recordPermission {
        case .granted: return .granted
        case .denied: return .denied
        default: return .notAsked
        }
        #endif
    }

    /// The Puma keyboard puts the text in: there is no Accessibility to ask for.
    public var canPaste: Bool { true }

    public func askForMicrophone() async -> Bool {
        if hearsFile { return true }
        #if targetEnvironment(simulator)
        return false
        #else
        return await AVAudioApplication.requestRecordPermission()
        #endif
    }

    /// A phone types through the Puma keyboard, so there is nothing to ask early but the microphone, asked when used.
    public func askEarly(onTyping: @escaping @MainActor () -> Void) {}

    public func open(_ pane: SettingsPane) { URL(string: UIApplication.openSettingsURLString).map(open) }

    public func open(_ url: URL) { UIApplication.shared.open(url) }
}
#endif
