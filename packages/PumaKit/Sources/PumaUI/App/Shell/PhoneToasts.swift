import PumaCore
import SwiftUI

/// Puma's one kind of alert on the phone, the Mac's own toasts, on whatever page stands: the microphone refused or lost,
/// nothing heard, the speech model that did not load. Never an alert of iOS. No toast, no room.
struct PhoneToasts: View {
    let toasts: Toasts

    var body: some View {
        if !toasts.all.isEmpty {
            ToastStack(toasts.all, in: .window, act: toasts.act, dismiss: toasts.dismiss, hold: toasts.hold, say: toasts.say)
                .padding(.horizontal, Space.l).padding(.bottom, Space.s)
        }
    }
}
