import SwiftUI

/// One voice: two things it said, and who it is.
struct SpeakerForm: View {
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
                .overlay(alignment: .topLeading) { if isOpen { list.offset(y: Metrics.nameField + Space.xs).arrives(.veil) } }.padding(.top, Space.xs)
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
