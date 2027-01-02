import SwiftUI

/// The way to connect the calendar on the phone: a card with a line and Connect, and a round − that folds it to one slim
/// row, `ConnectOffer` on a card.
public struct CalendarOffer: View {
    private let isFolded: Bool
    private let connect: () -> Void
    private let fold: () -> Void

    public init(isFolded: Bool, connect: @escaping () -> Void, fold: @escaping () -> Void) {
        self.isFolded = isFolded
        self.connect = connect
        self.fold = fold
    }

    public var body: some View {
        if isFolded {
            ConnectOffer("Connect your calendar", action: "Connect", act: connect)
                .padding(.horizontal, Space.m).frame(minHeight: Metrics.Phone.noteRow).surface(.card)
        } else {
            VStack(alignment: .leading, spacing: Space.m) {
                SpreadRow(alignment: .top) {
                    RowIcon("calendar", look: .calendar)
                } trailing: {
                    RoundButton("minus", "Fold the calendar card", act: fold)
                }
                Text("Connect calendar").textStyle(.sheetTitle).accessibilityAddTraits(.isHeader)
                Text("See what comes next, and start its note in one tap.").textStyle(.detail, .soft).fixedSize(horizontal: false, vertical: true)
                Button("Connect", action: connect).buttonStyle(.filled(isMain: true))
            }
            .padding(Space.l).frame(maxWidth: .infinity, alignment: .leading).surface(.card)
        }
    }
}

/// A meeting to come: the line before it, green while it goes on, its name and when, and what can be done at its end.
public struct EventLine<Trailing: View>: View {
    private let title: String
    private let about: String
    private let isNow: Bool
    private let trailing: Trailing

    public init(_ title: String, about: String, isNow: Bool, @ViewBuilder trailing: () -> Trailing = { EmptyView() }) {
        self.title = title
        self.about = about
        self.isNow = isNow
        self.trailing = trailing()
    }

    public var body: some View {
        SpreadRow(spacing: Space.m) {
            EventMark(isNow: isNow)
            VStack(alignment: .leading, spacing: Space.xxs) {
                Text(title).textStyle(.row).lineLimit(1)
                Text(about).textStyle(.detail, .soft).lineLimit(1)
            }
        } trailing: {
            trailing
        }
    }
}

/// Nothing more to come today, on the card where the meetings stand: a grey tick and one line. It tells nothing new and
/// asks nothing: it is the card's empty state, not an alert.
public struct NothingMore: View {
    private let text: String

    public init(_ text: String) { self.text = text }

    public var body: some View {
        HStack(spacing: Space.m) {
            Image(systemName: "checkmark").font(Typeface.symbol(13, .bold)).foregroundStyle(Palette.onStrong).edgeIcon(text)
                .frame(width: Metrics.iconButton, height: Metrics.iconButton).background(Palette.faint, in: .circle).accessibilityHidden(true)
            Text(text).textStyle(.rowStrong).frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, Space.m).frame(minHeight: Metrics.Phone.noteRow).surface(.card)
    }
}
