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

    public init(_ text: String, title: String? = nil, symbol: String? = nil, close: (() -> Void)? = nil, @ViewBuilder actions: () -> Actions = { EmptyView() }) {
        self.text = text
        self.title = title
        self.symbol = symbol
        self.close = close
        self.actions = actions()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: Space.s) {
            SpreadRow {
                HStack(alignment: .firstTextBaseline, spacing: Space.s) {
                    if let symbol { Image(systemName: symbol).font(Typeface.symbol(14)).foregroundStyle(Palette.soft).edgeIcon(text).accessibilityHidden(true) }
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
