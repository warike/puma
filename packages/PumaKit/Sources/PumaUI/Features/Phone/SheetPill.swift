import PumaCore
import SwiftUI

/// The recording sheet's foot: the black bar itself, saying "Recording" after the time, the part it is pulled down into.
/// It alone reads the sound's levels, so the sheet's words do not draw again with every bit of sound.
struct SheetPill: View {
    let phone: PhoneApp

    var body: some View {
        RecordingBar(name: "Recording", since: phone.app.recorder.startedAt, levels: phone.app.recorder.levels, open: nil) { phone.stopNotetaker() }
    }
}
