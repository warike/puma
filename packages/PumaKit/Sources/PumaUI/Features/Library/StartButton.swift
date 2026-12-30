import PumaCore
import SwiftUI

/// Starts the notetaker, or shows the meeting it is writing down.
struct StartButton: View {
    let app: AppModel

    var body: some View {
        Button(app.recorder.mode == .noting ? "Recording…" : "Start Notetaker", systemImage: "record.circle") { app.startOrShowNotetaker() }.buttonStyle(.filled())
    }
}
