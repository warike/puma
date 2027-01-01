import PumaCore
import SwiftUI

/// "Name each voice and we'll relabel the whole transcript."
struct AssignSheet: View {
    let meeting: MeetingModel
    @State private var typed: [String: String] = [:]
    /// Whose list of names is open.
    @State private var open: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            SpreadRow(alignment: .top) {
                VStack(alignment: .leading, spacing: Space.s) {
                    Title("Assign speakers", .sheet)
                    Text("Name each voice and we’ll relabel the whole transcript.").textStyle(.body, .soft)
                }
            } trailing: {
                IconButton("xmark", "Close", isTipBelow: true, edge: .trailing, act: close)
            }
            .padding(.leading, Space.xxl).padding(.trailing, Space.l).padding(.top, Space.page).padding(.bottom, Space.m).zIndex(1)
            speakers
            ToastSlot()
            Hairline()
            SpreadRow(spacing: Space.s) {
            } trailing: {
                Button("Cancel", action: close).buttonStyle(.filled(height: Metrics.largeControl))
                Button("Save names") { meeting.name(typed) }.buttonStyle(.filled(isMain: true, height: Metrics.largeControl)).keyboardShortcut(.defaultAction)
            }
            .padding(.horizontal, Space.xxl).padding(.vertical, Space.l)
        }
        .surface(.sheet, radius: Metrics.cardRadius)
        .task {
            let voices = meeting.voices, given = meeting.note.names ?? [:]
            for who in meeting.speakers where given[who] != nil || voices.isYou(who) { typed[who] = voices.plain(who) }
        }
    }

    private var speakers: some View {
        PageScroll(scrollsTo: open) {
            VStack(alignment: .leading, spacing: Space.xxl) {
                // lint:allow foreach-self-id each speaker is there once
                ForEach(meeting.speakers, id: \.self) { who in
                    SpeakerForm(who: who, quotes: Voices.quotes(of: who, in: meeting.turns), name: typed[who] ?? "", choices: choices(who), isOpen: open == who) {
                        typed[who] = $0
                    } onOpen: { isOpen in
                        if isOpen { open = who } else if open == who { open = nil }
                    }
                    .id(who).zIndex(open == who ? 1 : 0)
                }
            }
            .padding(.horizontal, Space.xxl).padding(.top, Space.l).padding(.bottom, Space.underBar)  // room for the last list of names
        }
    }

    private func choices(_ who: String) -> [SpeakerForm.Choice] {
        Names.choices(for: who, typed: typed, from: meeting.knownPeople).map { name in
            SpeakerForm.Choice(name: name, isYou: name == meeting.me, isInvited: meeting.note.guests?.contains(name) == true)
        }
    }

    private func close() { meeting.isAssigning = false }
}
