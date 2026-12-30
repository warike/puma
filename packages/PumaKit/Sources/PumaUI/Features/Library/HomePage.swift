import PumaCore
import SwiftUI

/// What comes, what you dictated, and how much of it.
struct HomePage: View {
    let app: AppModel

    var body: some View {
        ScrollView {
            HStack(alignment: .top, spacing: Space.l) {
                LazyVStack(alignment: .leading, spacing: Space.m) {
                    HStack {
                        Text("Welcome back\(app.preferences.firstName.map { ", \($0)" } ?? "")").textStyle(.pageTitle)
                        Spacer()
                        StartButton(app: app)
                    }
                    .padding(.bottom, Space.m)
                    UpcomingCard(app: app).padding(.bottom, Space.l)
                    dictations
                }
                numbers.frame(width: Metrics.numbersColumn).padding(.top, Metrics.bar)
            }
            .padding(Space.page)
        }
    }

    @ViewBuilder private var dictations: some View {
        let days = app.library.dictationDays
        if days.isEmpty { Text("No dictations yet. Hold \(app.shortcuts.dictate) and speak.").textStyle(.body, .soft) }
        ForEach(days) { day in
            Text(day.day.dayTitle).textStyle(.caps, .soft)
            VStack(spacing: 0) {
                ForEach(day.notes) { note in
                    if note.id != day.notes.first?.id { Hairline() }
                    DictationRow(note: note) { app.delete(note.id) }
                }
            }
            .surface(.card).padding(.bottom, Space.m)
        }
    }

    private var numbers: some View {
        let numbers = app.library.numbers
        return VStack(alignment: .leading, spacing: Space.m) {
            number(numbers.words.formatted(.number.notation(.compactName)), "total words")
            number(numbers.notes.formatted(), "notes recorded")
            number(numbers.streak.formatted(), "day streak")
        }
        .frame(maxWidth: .infinity, alignment: .leading).padding(Space.l).surface(.card)
    }

    private func number(_ number: String, _ what: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: Space.s) {
            Text(number).textStyle(.figure)
            Text(what).textStyle(.body)
        }
    }
}

private struct DictationRow: View {
    let note: Note
    let delete: () -> Void
    @State private var isPointed = false

    var body: some View {
        HStack(alignment: .top, spacing: Space.m) {
            Text(note.date.time).textStyle(.detail, .soft).frame(width: Metrics.timeColumn, alignment: .leading)
            Text(note.text).textStyle(.body).textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading)
            HStack(spacing: 0) {
                CopyButton("Copy", edge: .trailing) { note.text }
                IconButton("trash", "Move to Trash", edge: .trailing, act: delete)
            }
            .opacity(isPointed ? 1 : 0)
        }
        .padding(Space.m).onPoint { isPointed = $0 }.zIndex(isPointed ? 1 : 0)
    }
}
