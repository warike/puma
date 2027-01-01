import PumaCore
import SwiftUI

/// The toasts, in the corner of the window the person types in; none in a window behind.
struct WindowToasts: View {
    let app: AppModel
    let window: WindowsModel.Window

    var body: some View {
        let toasts = app.toasts
        ToastStack(app.windows.key == window ? toasts.all : [], in: .window, act: toasts.act, dismiss: toasts.dismiss, hold: toasts.hold)
    }
}
