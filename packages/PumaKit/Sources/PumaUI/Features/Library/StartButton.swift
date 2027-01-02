import PumaCore
import SwiftUI

/// Starts the notetaker, or shows the meeting it is writing down.
struct StartButton: View {
    let app: AppModel

    var body: some View {
        NotetakerStart(isRecording: app.recorder.mode == .noting) { app.startOrShowNotetaker() }
    }
}
