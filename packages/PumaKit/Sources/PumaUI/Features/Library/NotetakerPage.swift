import PumaCore
import SwiftUI

/// The meetings: what comes, what was, and a question about all of them.
struct NotetakerPage: View {
    let app: AppModel
    @Bindable var library: LibraryModel

    var body: some View {
        HStack(spacing: 0) {
            list
            Hairline(.down)
            PreviewPane(note: library.preview).frame(width: Metrics.previewColumn)
        }
    }

    private var list: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                header.padding(.bottom, Space.xl).zIndex(1)
                UpcomingCard(app: app).padding(.bottom, Space.page)
                Text("Past notes").textStyle(.rowStrong).padding(.bottom, Space.s)
                Hairline(isStrong: true)
                if library.meetings.isEmpty { empty }
                ForEach(library.meetingDays) { day in
                    Text(day.day.dayTitle).textStyle(.caps, .soft).padding(.top, Space.l).padding(.bottom, Space.s)
                    ForEach(day.notes) { MeetingRow(app: app, note: $0) }
                }
            }
            .padding(.horizontal, Space.page).padding(.top, Space.page).padding(.bottom, Space.underBar)
        }
        .overlay(alignment: .bottom) {
            VStack(spacing: Space.m) {
                TalkAnswer(app: app, talk: app.libraryTalk)
                AskBar(hint: "Ask anything about your meetings", example: "What did I promise?") { app.libraryTalk.ask($0) }
            }
            .padding(.horizontal, Space.page).padding(.bottom, Space.l)
        }
    }

    private var header: some View {
        HStack(spacing: Space.s) {
            Text("Notetaker").textStyle(.pageTitle)
            Spacer()
            IconButton("gearshape", "Notetaker settings", isTipBelow: true) { library.settings = .notetaker }
            if let search = Binding($library.search) {
                SearchField("Search notes…", text: search) { library.search = nil }
                    .padding(.horizontal, Space.m).frame(width: Metrics.searchField, height: Metrics.control).surface(.quiet, radius: Metrics.controlRadius)
            } else { Button("Search", systemImage: "magnifyingglass") { library.search = "" }.buttonStyle(.filled()) }
            StartButton(app: app)
        }
    }

    private var empty: some View {
        let search = library.search ?? ""
        return Text(search.isEmpty ? "No meetings yet. Start the notetaker, or join a call and it offers to." : "Nothing with “\(search)”")
            .textStyle(.body, .soft).padding(.vertical, Space.xl)
    }
}
