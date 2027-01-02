import PumaCore
import SwiftUI

/// The notetaker while it writes the room down: the words as they are heard, and the pill that stops it.
struct RecordingPage: View {
    let phone: PhoneApp

    var body: some View {
        SpreadColumn(spacing: Space.l) {
            PageScroll {
                Text(verbatim: Word.join(phone.app.recorder.live[.room] ?? [])).textStyle(.live)
                    .frame(maxWidth: Metrics.Phone.page, alignment: .leading).padding(Space.page).frame(maxWidth: .infinity)
            }
        } bottom: {
            PillStack {
                RecordingPill(levels: phone.app.recorder.levels, look: .noting, since: phone.app.recorder.startedAt) { phone.app.notetaker.stop() }
            }
            .padding(.horizontal, Space.l).padding(.bottom, Space.xl)
        }
    }
}
