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
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: Space.s) {
                    Text("Assign speakers").textStyle(.sheetTitle)
                    Text("Name each voice and we’ll relabel the whole transcript.").textStyle(.body, .soft)
                }
                Spacer()
                IconButton("xmark", "Close", isTipBelow: true, edge: .trailing, act: close)
            }
            .padding(.leading, Space.xxl).padding(.trailing, Space.l).padding(.top, Space.page).padding(.bottom, Space.m).zIndex(1)
            speakers
            Hairline()
            HStack(spacing: Space.s) {
                Spacer()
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
        ScrollViewReader { proxy in
            ScrollView {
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
            .onChange(of: open) { if let open { withAnimation { proxy.scrollTo(open, anchor: .center) } } }
        }
    }

    private func choices(_ who: String) -> [SpeakerForm.Choice] {
        Names.choices(for: who, typed: typed, from: meeting.knownPeople).map { name in
            SpeakerForm.Choice(name: name, isYou: name == meeting.me, isInvited: meeting.note.guests?.contains(name) == true)
        }
    }

    private func close() { meeting.isAssigning = false }
}

/// One voice: two things it said, and who it is.
private struct SpeakerForm: View {
    struct Choice: Identifiable {
        let name: String
        let isYou: Bool
        let isInvited: Bool
        var id: String { name }
    }

    let who: String
    let quotes: [String]
    let name: String
    let choices: [Choice]
    let isOpen: Bool
    let onName: @MainActor (String) -> Void
    let onOpen: (Bool) -> Void

    private var newName: String? {
        let text = name.trimmingCharacters(in: .whitespaces)
        return text.isEmpty || choices.contains { $0.name.caseInsensitiveCompare(text) == .orderedSame } ? nil : text
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s) {
            HStack(spacing: Space.s) {
                VoiceDot(who)
                Text(who).textStyle(.caps)
            }
            // lint:allow foreach-self-id each quote is there once
            ForEach(quotes, id: \.self) { Text("“\($0)”").textStyle(.body, .soft).lineLimit(3).quoted() }
            NameField(text: name, isLarge: true, edit: onName, onFocus: onOpen)
                .overlay(alignment: .topLeading) { if isOpen { list.offset(y: Metrics.nameField + Space.xs) } }.padding(.top, Space.xs)
        }
    }

    @ViewBuilder private var list: some View {
        if !choices.isEmpty || newName != nil {
            VStack(spacing: Space.xxs) {
                ForEach(choices) { choice in row(choice.name, choice.isYou ? "You" : choice.isInvited ? "Invited to this meeting" : nil, pick: choice.name) { Face(choice.name) } }
                if let newName { row("Add “\(newName)”", nil, pick: newName) { Face(nil) } }
            }
            .padding(Space.xs).surface(.list, radius: Metrics.fieldRadius)
        }
    }

    private func row(_ title: String, _ about: String?, pick name: String, @ViewBuilder face: () -> Face) -> some View {
        Button {
            onName(name)
            onOpen(false)
        } label: {
            HStack(spacing: Space.m) {
                face()
                VStack(alignment: .leading, spacing: Space.xxs) {
                    Text(title).textStyle(.rowStrong)
                    if let about { Text(about).textStyle(.small, .soft) }
                }
            }
        }
        .buttonStyle(.row(height: Metrics.meetingRow))
    }
}
