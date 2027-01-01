import PumaCore
import SwiftUI

/// The meetings: what comes, what was, and a question about all of them.
struct NotetakerPage: View {
    let app: AppModel
    let library: LibraryModel

    var body: some View {
        HStack(spacing: 0) {
            list
            Hairline(.down)
            PreviewPane(note: library.preview).frame(width: Metrics.previewColumn)
        }
    }

    private var list: some View {
        PageScroll {
            LazyVStack(alignment: .leading, spacing: 0) {
                header.padding(.bottom, Space.xl).zIndex(1)
                UpcomingCard(app: app).padding(.bottom, Space.page)
                Text("Past notes").textStyle(.rowStrong).padding(.bottom, Space.s)
                Hairline(isStrong: true)
                if library.meetings.isEmpty { empty }
                ForEach(library.meetingDays) { day in
                    SectionHeader(day.day.dayTitle).padding(.top, Space.l).padding(.bottom, Space.s)
                    ForEach(day.notes) { MeetingRow(app: app, note: $0) }
                }
            }
            .padding(.horizontal, Space.page).padding(.top, Space.page).padding(.bottom, Space.underBar)
        }
        .overlay(alignment: .bottom) {
            VStack(spacing: Space.m) {
                TalkAnswer(app: app, talk: app.libraryTalk)
                AskBar(hint: "Ask anything about your meetings", canAsk: app.libraryTalk.hasSomethingToRead) { app.libraryTalk.ask($0) }
            }
            .padding(.horizontal, Space.page).padding(.bottom, Space.l)
        }
    }

    private var header: some View {
        SpreadRow(spacing: Space.s) {
            Title("Notetaker", .page)
        } trailing: {
            IconButton("gearshape", "Notetaker settings", isTipBelow: true) { library.settings = .notetaker }
            if let search = library.search {
                SearchField("Search notes…", text: search, edit: { library.search = $0 }, close: { library.search = nil })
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
