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

/// Starts the notetaker, or shows the meeting it is writing down.
struct StartButton: View {
    let app: AppModel

    var body: some View {
        Button(app.recorder.mode == .noting ? "Recording…" : "Start Notetaker", systemImage: "record.circle") { app.startOrShowNotetaker() }.buttonStyle(.filled())
    }
}

private struct MeetingRow: View {
    let app: AppModel
    let note: Note

    private var isPointed: Bool { app.library.pointed == note.id }

    var body: some View {
        HStack(spacing: Space.m) {
            RowIcon("doc.text", look: .file)
            VStack(alignment: .leading, spacing: Space.xxs) {
                Text(note.name).textStyle(.row).lineLimit(1)
                HStack(spacing: Space.xs) {
                    Text("\(note.date.time) • \(note.seconds.clock)").textStyle(.detail, .soft)
                    if isPointed, note.summary == nil {
                        Button("Write the summary") { app.open(note, summarize: true) }.buttonStyle(.words(isUnderlined: true)).textStyle(.detail)
                    }
                }
            }
            Spacer()
            if isPointed {
                MoreMenu {
                    Button("Open") { app.open(note) }
                    Button("Copy transcript") { Clipboard.copy(note.text) }
                    Section { Button("Move to Trash", role: .destructive) { app.delete(note.id) } }
                }
            }
        }
        .padding(.horizontal, Space.s).frame(height: Metrics.meetingRow)
        .hoverHighlight { if $0 { app.library.pointed = note.id } }
        .onTapGesture { app.open(note) }.accessibilityAddTraits(.isButton)
    }
}

/// The meeting the pointer is on, at a glance.
private struct PreviewPane: View {
    private static let letters = 700
    let note: Note?

    var body: some View {
        ScrollView {
            if let note {
                VStack(alignment: .leading, spacing: Space.s) {
                    Text(note.name).textStyle(.heading)
                    Text("\(note.date.dayTitle) • \(note.date.time)").textStyle(.body, .soft).padding(.bottom, Space.s)
                    MarkdownText(note.summary ?? String(note.text.prefix(Self.letters)), size: .small, tone: note.summary == nil ? .soft : .ink)
                }
                .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, Space.l).padding(.vertical, Space.xxl)
            }
        }
        .pane(.preview)
    }
}
