import PumaCore
import SwiftUI

/// The recording sheet's pill: the bars, the time and Stop. It alone reads the sound's levels, so the sheet's words do
/// not draw again with every bit of sound.
struct SheetPill: View {
    let phone: PhoneApp

    var body: some View {
        PillStack {
            RecordingPill(levels: phone.app.recorder.levels, look: .noting, since: phone.app.recorder.startedAt) { phone.stopNotetaker() }
        }
    }
}
