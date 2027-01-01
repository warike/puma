import PumaCore
import SwiftUI

/// The app on the iPhone and the iPad: the notes, the notetaker while it runs, or the note that is read.
public struct PhoneShell: View {
    private let phone: PhoneApp

    public init(phone: PhoneApp) { self.phone = phone }

    public var body: some View {
        if phone.app.recorder.mode == .noting {
            RecordingPage(phone: phone).frame(maxWidth: .infinity, maxHeight: .infinity).pane(.page)
        } else {
            // A note opens over the notes, with iOS's own back button to them.
            NavigationStack {
                NotesPage(phone: phone).frame(maxWidth: .infinity, maxHeight: .infinity).pane(.page)
                    .onAppear { Signposts.end(.launchToPage) }
                    .navigationTitle("Notes").barHidden()
                    .navigationDestination(isPresented: Bindable(phone).isReading) {
                        NotePage(phone: phone).frame(maxWidth: .infinity, maxHeight: .infinity).pane(.page)
                    }
            }
        }
    }

}

/// The Puma keyboard, in the keyboard's own extension. It hands on SwiftUI's way to open Puma, the one a keyboard may use.
public struct KeyboardShell: View {
    @Environment(\.openURL) private var openURL
    private let keyboard: KeyboardModel
    private let typing: TypingModel
    private let needsGlobe: Bool
    private let onOpen: @MainActor (OpenURLAction) -> Void

    /// `needsGlobe`: iOS draws no globe of its own under this keyboard (`needsInputModeSwitchKey`).
    public init(keyboard: KeyboardModel, typing: TypingModel, needsGlobe: Bool, onOpen: @escaping @MainActor (OpenURLAction) -> Void) {
        self.keyboard = keyboard
        self.typing = typing
        self.needsGlobe = needsGlobe
        self.onOpen = onOpen
    }

    public var body: some View {
        KeyboardPage(keyboard: keyboard, typing: typing, needsGlobe: needsGlobe).onAppear {
            Signposts.end(.keyboardLoad)
            onOpen(openURL)
        }
    }
}
