import PumaCore
import SwiftUI

/// The ask bar under a meeting. A view of its own: while it records it follows the live words, and the page does not.
struct MeetingAsk: View {
    let talk: TalkModel

    var body: some View {
        AskBar(hint: "Ask anything", canAsk: talk.hasSomethingToRead) { talk.ask($0) }
    }
}
