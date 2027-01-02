import SwiftUI

/// A note as a row shows it: its tile, its name, and a line under it. The Mac's list and the phone's both draw it, each
/// in its own row: the Mac's with what can be done under the pointer, the phone's as a card a finger opens.
public struct NoteFace<Detail: View>: View {
    private let name: String
    private let symbol: String
    private let tone: Tone
    private let open: (() -> Void)?
    private let detail: Detail

    /// `open`: for one who reads the screen, the name is the button that opens the note.
    public init(_ name: String, symbol: String = "doc.text", tone: Tone = .ink, open: (() -> Void)? = nil, @ViewBuilder detail: () -> Detail) {
        self.name = name
        self.symbol = symbol
        self.tone = tone
        self.open = open
        self.detail = detail()
    }

    public var body: some View {
        HStack(spacing: Space.m) {
            RowIcon(symbol, look: .file)
            VStack(alignment: .leading, spacing: Space.xxs) {
                if let open {
                    Text(name).textStyle(.row, tone).lineLimit(1).accessibilityAddTraits(.isButton).accessibilityAction { open() }
                } else {
                    Text(name).textStyle(.row, tone).lineLimit(1)
                }
                detail
            }
        }
    }
}

/// A note in the phone's list: a card with its tile, its name and its time, a green "Recording" while it is made, or
/// "Writing the summary…". The open one is marked, as the chosen row of a list is.
public struct NoteRow: View {
    /// What the line under the name says.
    public enum Stage: Equatable {
        /// `found`: a result of the search, with its day and the words around what was searched for.
        case saved(time: String), recording, writing, found(day: String, glimpse: String?)

        /// The words of the line, as VoiceOver reads them too.
        var words: String {
            switch self {
            case .saved(let time): time
            case .found(let day, let glimpse): glimpse.map { "\(day) • “\($0)”" } ?? day
            case .recording: "Recording"
            case .writing: "Writing the summary…"
            }
        }

        var symbol: String { self == .recording || self == .writing ? "waveform" : "doc.text" }
    }

    private let name: String
    private let stage: Stage
    private let isOpen: Bool
    private let open: () -> Void

    public init(_ name: String, stage: Stage, isOpen: Bool = false, open: @escaping () -> Void) {
        self.name = name
        self.stage = stage
        self.isOpen = isOpen
        self.open = open
    }

    public var body: some View {
        Button(action: open) {
            NoteFace(name, symbol: stage.symbol, tone: stage == .writing ? .soft : .ink) { detail }
        }
        .buttonStyle(.row(height: Metrics.Phone.noteRow, isSelected: isOpen)).surface(.card).accessibilityAddTraits(isOpen ? .isSelected : [])
    }

    @ViewBuilder private var detail: some View {
        if stage == .recording {
            HStack(spacing: Space.xs) {
                Circle().fill(Palette.hearing).frame(width: Metrics.dot, height: Metrics.dot).accessibilityHidden(true)
                Text(stage.words).font(Typeface.detail).foregroundStyle(Palette.recording)
            }
        } else {
            Text(stage.words).textStyle(.detail, .soft).lineLimit(2)
        }
    }
}

/// Starts the notetaker, or shows the meeting it is writing down. On the Mac a filled button with its words; on the
/// iPhone and the iPad the round record button that floats over the list.
public struct NotetakerStart: View {
    private let isRecording: Bool
    private let act: () -> Void

    public init(isRecording: Bool, act: @escaping () -> Void) {
        self.isRecording = isRecording
        self.act = act
    }

    static func name(isRecording: Bool) -> String { isRecording ? "Recording…" : "Start Notetaker" }

    public var body: some View {
        #if os(macOS)
        Button(Self.name(isRecording: isRecording), systemImage: "record.circle", action: act).buttonStyle(.filled())
        #else
        RoundButton(.record, Self.name(isRecording: isRecording), tone: .dark, size: .record, act: act)
        #endif
    }
}
