import PumaCore
import SwiftUI

/// A note's summary as its page shows it, on the Mac and on the phone: the step being made, the draft as it is written,
/// the summary, or why there is none. What can be done with a written summary, and where there is none, the page gives.
public struct SummaryContent<Written: View, Missing: View>: View {
    private let stage: SummaryStage
    private let step: (title: String, number: Int)?
    private let written: Written
    private let missing: Missing

    /// `step`: what is being made, and which of the three steps it is.
    public init(_ stage: SummaryStage, step: (title: String, number: Int)?, @ViewBuilder written: () -> Written, @ViewBuilder missing: () -> Missing) {
        self.stage = stage
        self.step = step
        self.written = written()
        self.missing = missing()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: Space.xl) {
            if let step { StepCard(step.title, step: step.number, of: 3) }
            switch stage {
            case .writing(let draft):
                Group { if draft.isEmpty { WaitingLines() } else { MarkdownText(draft, tone: .faint) } }
                    .shimmer().padding(Space.xl).frame(maxWidth: .infinity, alignment: .leading).surface(.draft)
            case .afterTheMeeting: Text("The summary is written when the meeting ends.").textStyle(.body, .soft)
            case .written(let summary):
                MarkdownText(summary)
                written
            case .missing(let trouble):
                if let trouble { Text(trouble).textStyle(.body, .alarm) }
                missing
            case .waiting: EmptyView()
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// What can be done with a note, in its `MoreMenu`: the same lines, in the same order, on the Mac and on the phone.
/// `share`: the note as it is shared, where the menu holds Share too; the Mac's note has its own button for it.
public struct NoteMenuItems: View {
    /// The note as it is shared, written only when the person shares it: a two-hour note is long, and the menu draws
    /// with every change of the page.
    public struct Shared: Transferable, Sendable {
        private let note: Note
        private let voices: Voices

        public init(_ note: Note, voices: Voices) {
            self.note = note
            self.voices = voices
        }

        public static var transferRepresentation: some TransferRepresentation { ProxyRepresentation { Material.shared($0.note, voices: $0.voices) } }
    }

    private let transcript: () -> String
    private let hasTranscript: Bool
    private let summary: String?
    private let share: Shared?
    private let isFinished: Bool
    private let trash: () -> Void

    /// `transcript`: made only when it is copied. `isFinished`: the note is no longer recorded, so it can be shared and trashed.
    public init(transcript: @escaping () -> String, hasTranscript: Bool, summary: String?, share: Shared? = nil, isFinished: Bool, trash: @escaping () -> Void) {
        self.transcript = transcript
        self.hasTranscript = hasTranscript
        self.summary = summary
        self.share = share
        self.isFinished = isFinished
        self.trash = trash
    }

    public var body: some View {
        MenuItem(.copyTranscript) { Clipboard.copy(transcript()) }.disabled(!hasTranscript)
        MenuItem(.copySummary) { Clipboard.copy(summary ?? "") }.disabled(summary == nil)
        if let share {
            ShareLink(item: share, preview: SharePreview("Note")) {
                // lint:allow edge-icon the system draws the lines of a menu, and their signs
                Label { Text("Share") } icon: { Image(systemName: "square.and.arrow.up") }
            }
            .disabled(!isFinished)
        }
        Section { MenuItem(.moveToTrash, act: trash).disabled(!isFinished) }
    }
}
