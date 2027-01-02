import SwiftUI

/// A soft word that stands in the page and covers nothing: the transcript that gets better after the meeting, what the
/// phone's notetaker hears, or a note started by mistake. It may be closed, and may offer what can be done about it. It is
/// never an alert: what must reach the person wherever they are is a toast.
public struct SoftNotice<Actions: View>: View {
    private let text: String
    private let title: String?
    private let symbol: String?
    private let close: (() -> Void)?
    private let actions: Actions

    /// A notice that asks something: what can be done about it stands under its words. It has no cross: its answers close it.
    public init(_ text: String, title: String? = nil, symbol: String? = nil, @ViewBuilder actions: () -> Actions) {
        self.text = text
        self.title = title
        self.symbol = symbol
        close = nil
        self.actions = actions()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: Space.s) {
            SpreadRow {
                HStack(alignment: .firstTextBaseline, spacing: Space.s) {
                    if let symbol { NoticeGlyph(symbol, beside: text) }
                    VStack(alignment: .leading, spacing: Space.xxs) {
                        if let title { Text(title).textStyle(.bodyStrong).accessibilityAddTraits(.isHeader) }
                        Text(text).textStyle(.body, .soft).fixedSize(horizontal: false, vertical: true)
                    }
                }
            } trailing: {
                if let close { IconButton("xmark", "Close", edge: .trailing, act: close) }
            }
            actions
        }
        // Room above and below for a notice that wraps; one or two lines still stand in the banner's usual height.
        .padding(.vertical, Space.xs).banner()
    }
}

extension SoftNotice where Actions == EmptyView {
    /// A notice that only tells, with a cross when it can be closed.
    public init(_ text: String, title: String? = nil, symbol: String? = nil, close: (() -> Void)? = nil) {
        self.text = text
        self.title = title
        self.symbol = symbol
        self.close = close
        actions = EmptyView()
    }
}

/// The two answers under a notice that asks, as wide as it, side by side: yes the main one, no in the colour of what
/// cannot be undone, with room above them so they do not stand against its words.
public struct NoticeAnswers: View {
    private let yes: String
    private let no: String
    private let answer: (_ isYes: Bool) -> Void

    public init(yes: String, no: String, answer: @escaping (_ isYes: Bool) -> Void) {
        self.yes = yes
        self.no = no
        self.answer = answer
    }

    public var body: some View {
        HStack(spacing: Space.s) {
            Button { answer(true) } label: { Text(yes).frame(maxWidth: .infinity) }.buttonStyle(.filled(isMain: true, height: Metrics.touch))
            Button(role: .destructive) { answer(false) } label: { Text(no).frame(maxWidth: .infinity) }.buttonStyle(.filled(height: Metrics.touch))
        }
        .padding(.top, Space.s)
    }
}

/// A quiet line with its glyph before it, that covers nothing and asks nothing, as the recording sheet's word to ask the
/// people in the room. VoiceOver reads the words alone.
public struct Hint: View {
    private let text: String
    private let symbol: String

    public init(_ text: String, symbol: String) {
        self.text = text
        self.symbol = symbol
    }

    public var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: Space.s) {
            NoticeGlyph(symbol, beside: text)
            Text(text).textStyle(.detail, .soft).fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// The quiet glyph before the words of a notice or a hint; VoiceOver reads the words alone.
private struct NoticeGlyph: View {
    private let symbol: String
    private let text: String

    init(_ symbol: String, beside text: String) {
        self.symbol = symbol
        self.text = text
    }

    var body: some View {
        Image(systemName: symbol).font(Typeface.symbol(14)).foregroundStyle(Palette.soft).edgeIcon(text).accessibilityHidden(true)
    }
}
