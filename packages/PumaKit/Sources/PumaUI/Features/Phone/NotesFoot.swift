import PumaCore
import SwiftUI

/// What floats at the foot of the Notetaker: the round record button, or, while a note is recorded, the black bar that
/// the sheet is pulled down into. It alone reads the sound's levels, so the notes do not draw again with them.
struct NotesFoot: View {
    let phone: PhoneApp

    /// Over the foot, Puma's one kind of alert, the Mac's own toasts: the microphone refused, nothing heard. Never an
    /// alert of iOS. The list scrolls on above them, so they cover none of its buttons.
    var body: some View {
        let toasts = phone.app.toasts
        VStack(spacing: Space.m) {
            // No toast, no room: the foot stands where it always does.
            if !toasts.all.isEmpty {
                ToastStack(toasts.all, in: .window, act: toasts.act, dismiss: toasts.dismiss, hold: toasts.hold).padding(.horizontal, Space.l)
            }
            foot
        }
    }

    @ViewBuilder private var foot: some View {
        switch phone.foot {
        case .bar(let id):
            RecordingBar(name: phone.app.notes.note(id)?.shortTitle ?? "", since: phone.app.recorder.startedAt, levels: phone.app.recorder.levels,
                         open: { phone.openSheet() }, stop: { phone.stopNotetaker() })
                .frame(maxWidth: Metrics.Phone.page).padding(.horizontal, Space.l)
        case .start: NotetakerStart(isRecording: false) { phone.startNotetaker() }
        // The sheet is up over the page: neither stands under it.
        case .hidden: EmptyView()
        }
    }
}
