import PumaCore
import SwiftUI

/// The app on the iPhone and the iPad: the first start until it is finished, then the Notetaker's and the Dictation's
/// tabs, the notetaker while it runs, or the note that is read. Settings open over the Dictation page, with iOS's own
/// back button to it.
public struct PhoneShell: View {
    @Bindable private var phone: PhoneApp

    public init(phone: PhoneApp) { self.phone = phone }

    public var body: some View {
        if let welcome = phone.welcome, welcome.step != .finished {
            WelcomePage(welcome: welcome).frame(maxWidth: .infinity, maxHeight: .infinity).pane(.page)
                .onAppear { Signposts.end(.launchToPage) }
        } else if phone.app.recorder.mode == .noting {
            RecordingPage(phone: phone).frame(maxWidth: .infinity, maxHeight: .infinity).pane(.page)
        } else {
            PageTabs(selection: $phone.page, items: [.init(.notetaker, "Notetaker", symbol: "waveform"), .init(.dictation, "Dictation", symbol: "mic")]) { page in
                switch page {
                case .notetaker: notetaker
                case .dictation: dictation
                }
            }
            .onAppear { Signposts.end(.launchToPage) }
        }
    }

    // A note opens over the notes, with iOS's own back button to them.
    private var notetaker: some View {
        PushStack(isPushed: phone.isReading, back: phone.closeNote) {
            NotesPage(phone: phone).frame(maxWidth: .infinity, maxHeight: .infinity).pane(.page)
                .navigationTitle("Notes").barHidden()
        } pushed: {
            NotePage(phone: phone).frame(maxWidth: .infinity, maxHeight: .infinity).pane(.page)
        }
    }

    private var dictation: some View {
        PushStack(isPushed: phone.settingsOver == .dictation, back: { phone.showSettings(false, over: .dictation) }) {
            DictationPage(phone: phone).frame(maxWidth: .infinity, maxHeight: .infinity).pane(.page)
        } pushed: {
            PhoneSettingsPage(preferences: phone.app.preferences).frame(maxWidth: .infinity, maxHeight: .infinity).pane(.page)
        }
    }
}

/// The Puma keyboard, in the keyboard's own extension. It hands on SwiftUI's way to open Puma, the one a keyboard may use.
public struct KeyboardShell: View {
    @Environment(\.openURL) private var openURL
    private let keyboard: KeyboardModel
    private let needsGlobe: Bool
    private let onOpen: @MainActor (OpenURLAction) -> Void

    /// `needsGlobe`: iOS draws no globe of its own under this keyboard (`needsInputModeSwitchKey`).
    public init(keyboard: KeyboardModel, needsGlobe: Bool, onOpen: @escaping @MainActor (OpenURLAction) -> Void) {
        self.keyboard = keyboard
        self.needsGlobe = needsGlobe
        self.onOpen = onOpen
    }

    public var body: some View {
        KeyboardPage(keyboard: keyboard, needsGlobe: needsGlobe).onAppear {
            Signposts.end(.keyboardLoad)
            onOpen(openURL)
        }
    }
}
