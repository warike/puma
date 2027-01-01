import PumaStartup
import PumaUI
import SwiftUI

/// Puma on the iPhone and the iPad: one screen, and the keyboard's app behind it.
@main
struct PumaApp: App {
    @State private var phone = PhoneStartup.app(soundFile: Self.soundFile, lostAfter: Self.lostAfter)
    @Environment(\.scenePhase) private var phase

    var body: some Scene {
        WindowGroup {
            PhoneShell(phone: phone)
                .onOpenURL { _ in Task { await phone.openedByKeyboard() } }
                .onChange(of: phase) { if phase == .active { phone.wake() } }
                .task {
                    phone.app.start()
                    phone.start()
                    await phone.app.recorder.load()
                }
        }
    }

    /// `-PumaSoundFile <path>`: the simulator hears a recording instead of the room, whose microphone is the Mac's own.
    private static var soundFile: URL? {
        #if DEBUG
        UserDefaults.standard.string(forKey: "PumaSoundFile").map { URL(fileURLWithPath: $0) }
        #else
        nil
        #endif
    }

    /// `-PumaSoundLostAfter <seconds>`: that recording's microphone goes away, for the walk.
    private static var lostAfter: Duration? {
        #if DEBUG
        let seconds = UserDefaults.standard.double(forKey: "PumaSoundLostAfter")
        return seconds > 0 ? .seconds(seconds) : nil
        #else
        nil
        #endif
    }
}
