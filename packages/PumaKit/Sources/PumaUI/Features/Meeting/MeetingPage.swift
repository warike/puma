import PumaCore
import SwiftUI

/// A meeting: its title, what you wrote, what was said, and the summary.
struct MeetingPage: View {
    let app: AppModel
    @Bindable var meeting: MeetingModel

    init(app: AppModel) {
        self.app = app
        meeting = app.meeting
    }

    var body: some View {
        ZStack {
            VStack(alignment: .leading, spacing: 0) {
                MeetingBar(app: app).zIndex(1)
                TitleField("New note", text: meeting.note.title ?? "") { meeting.edit(title: $0) }
                    .padding(.horizontal, Space.xxl).padding(.top, Space.xl).id(meeting.id)
                Text(meeting.note.date.dayTitle).textStyle(.body).tagged().padding(.horizontal, Space.xxl).padding(.top, Space.s)
                tabs.padding(.horizontal, Space.xxl).padding(.top, Space.xl)
                Hairline()
                PageSwitch(meeting.tab) { page }
                footer
            }
            SheetLayer(isShown: meeting.isAssigning) {
                AssignSheet(meeting: meeting).frame(maxWidth: Metrics.assignSheet.width, maxHeight: Metrics.assignSheet.height).padding(.horizontal, Space.m).padding(.vertical, Space.xl)
            }
        }
        .textStyle(.body).frame(minWidth: Metrics.meetingMinimum.width, minHeight: Metrics.meetingMinimum.height).pane(.page)
    }

    private var tabs: some View {
        SelectionGroup(meeting.tab) {
            HStack(spacing: Space.xl) { tabTitles }
        }
    }

    @ViewBuilder private var tabTitles: some View {
        TabTitle("My thoughts", isSelected: meeting.tab == .thoughts) { meeting.tab = .thoughts }
        TabTitle("Transcript", isSelected: meeting.tab == .transcript, isWorking: meeting.step == .transcript || meeting.step == .speakers) {
            meeting.tab = .transcript
        } mark: {
            if meeting.phase == .recording { ListeningMark(hears: meeting.hears) }
        }
        TabTitle("Summary", isSelected: meeting.tab == .summary, isWorking: meeting.step != nil) { meeting.tab = .summary } mark: {
            TurningStar(isTurning: meeting.step != nil)
        }
    }

    @ViewBuilder private var page: some View {
        switch meeting.tab {
        case .thoughts:
            LongTextField("My thoughts", text: meeting.note.thoughts ?? "") { meeting.edit(thoughts: $0) }
                .padding(.horizontal, Space.page).padding(.vertical, Space.xl).id(meeting.id)
        case .transcript: TranscriptPane(meeting: meeting)
        case .summary: SummaryPane(app: app, meeting: meeting)
        }
    }

    private var footer: some View {
        let isRecording = meeting.phase == .recording
        return VStack(spacing: Space.m) {
            if isRecording { Text("Always get consent when transcribing others.").textStyle(.small, .soft) }
            HStack(spacing: Space.s) {
                Button { if isRecording { app.notetaker.stop() } else { app.notetaker.resume() } } label: {
                    HStack(spacing: Space.s) {
                        RecordMark(isRecording: isRecording)
                        Text(isRecording ? "Stop" : "Resume")
                    }
                }
                .buttonStyle(.capsule(isLarge: true))
                AskBar(hint: "Ask anything", example: isRecording ? "What did I miss?" : "Write a follow-up email") { app.meetingTalk.ask($0) }
            }
        }
        .padding(.horizontal, Space.xxl).padding(.top, Space.m).padding(.bottom, Space.xl)
        .overlay(alignment: .bottom) { TalkAnswer(app: app, talk: app.meetingTalk).padding(.horizontal, Space.xxl).padding(.bottom, Space.windowButtons) }
    }
}
