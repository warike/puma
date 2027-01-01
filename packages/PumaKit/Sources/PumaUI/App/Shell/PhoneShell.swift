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
                    .navigationTitle("Notes").barHidden()
                    .navigationDestination(isPresented: Bindable(phone).isReading) {
                        NotePage(phone: phone).frame(maxWidth: .infinity, maxHeight: .infinity).pane(.page)
                    }
            }
        }
    }

}

/// The Puma keyboard, in the keyboard's own extension.
public struct KeyboardShell: View {
    private let keyboard: KeyboardModel

    public init(keyboard: KeyboardModel) { self.keyboard = keyboard }

    public var body: some View { KeyboardPage(keyboard: keyboard) }
}
