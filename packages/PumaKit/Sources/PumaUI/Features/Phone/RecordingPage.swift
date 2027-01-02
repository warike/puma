import PumaCore
import SwiftUI

/// The recording sheet: the words as they are heard, at the top and larger; what Puma hears, until it is closed; and at
/// its foot the line about asking the room and the pill that stops it. One surface: the sheet's own ground.
struct RecordingPage: View {
    let phone: PhoneApp

    private var recorder: Recorder { phone.app.recorder }

    var body: some View {
        SpreadColumn(alignment: .leading, spacing: Space.l) {
            VStack(alignment: .leading, spacing: Space.l) {
                if !phone.app.preferences.knowsTheRoom {
                    SoftNotice("Puma hears the room around you. Calls and meeting apps aren't captured.", symbol: "ear",
                               close: { phone.app.preferences.knowsTheRoom = true })
                }
                LiveWords(Word.join(recorder.live[.room] ?? []), in: .sheet)
            }
        } bottom: {
            VStack(alignment: .leading, spacing: Space.m) {
                Text("Ask the people in the room before you record them.").textStyle(.detail, .soft)
                PillStack {
                    RecordingPill(levels: recorder.levels, look: .noting, since: recorder.startedAt) { phone.stopNotetaker() }
                }
            }
        }
        .padding(.horizontal, Space.l).padding(.top, Space.xl).padding(.bottom, Space.l)
        .frame(maxWidth: Metrics.Phone.page).frame(maxWidth: .infinity)
    }
}
