import SwiftUI

/// What is being said, while the notetaker runs and the note itself is not open.
struct IslandTalk: View {
    let app: AppModel

    var body: some View {
        IslandTalkPane { Conversation(app.meeting.turns, voices: app.meeting.voices) }
    }
}
