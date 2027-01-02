import PumaCore
import SwiftUI

/// The app on the iPhone and the iPad: the Notetaker, the note that is read, and the recording sheet over them. Settings
/// and Search come with their own pages.
public struct PhoneShell: View {
    private let phone: PhoneApp

    public init(phone: PhoneApp) { self.phone = phone }

    public var body: some View {
        // A note opens over the notes, with iOS's own back button to them. The recording sheet rises over both.
        NavigationStack {
            NotesPage(phone: phone, openSettings: {}, openSearch: {}).frame(maxWidth: .infinity, maxHeight: .infinity).pane(.page)
                .onAppear { Signposts.end(.launchToPage) }
                .navigationDestination(isPresented: Bindable(phone).isReading) {
                    NotePage(phone: phone).frame(maxWidth: .infinity, maxHeight: .infinity).pane(.page)
                }
        }
        .recordingSheet(isUp: phone.isSheetUp, pull: { phone.pullDown() }) { RecordingPage(phone: phone) }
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
