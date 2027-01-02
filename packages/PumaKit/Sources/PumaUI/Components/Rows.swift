import SwiftUI

/// A place to go, in the column at the side.
public struct SideRow: View {
    private let title: String
    private let symbol: String
    private let isSelected: Bool
    private let go: () -> Void

    public init(_ title: String, symbol: String, isSelected: Bool = false, go: @escaping () -> Void) {
        self.title = title
        self.symbol = symbol
        self.isSelected = isSelected
        self.go = go
    }

    public var body: some View {
        Button(action: go) {
            HStack(spacing: Space.m) {
                Image(systemName: symbol).font(Typeface.symbol(13)).edgeIcon(title).frame(width: Metrics.glyph)
                Text(title).textStyle(.bodyStrong)
            }
        }
        .buttonStyle(.row(height: Metrics.control, isSelected: isSelected)).accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// A line with what it is at its start and what can be done with it at its end, and the room between them.
/// With `spreads` false the two stand side by side, for a line whose start fills it at times.
public struct SpreadRow<Leading: View, Trailing: View>: View {
    private let alignment: VerticalAlignment
    private let spacing: CGFloat?
    private let spreads: Bool
    private let leading: Leading
    private let trailing: Trailing

    public init(alignment: VerticalAlignment = .center, spacing: CGFloat? = nil, spreads: Bool = true,
                @ViewBuilder _ leading: () -> Leading, @ViewBuilder trailing: () -> Trailing) {
        self.alignment = alignment
        self.spacing = spacing
        self.spreads = spreads
        self.leading = leading()
        self.trailing = trailing()
    }

    public var body: some View {
        HStack(alignment: alignment, spacing: spacing) {
            leading
            if spreads { Spacer() }
            trailing
        }
    }
}

/// A column with what comes first at its top and the rest at its foot, and the room between them.
public struct SpreadColumn<Top: View, Bottom: View>: View {
    private let alignment: HorizontalAlignment
    private let spacing: CGFloat?
    private let top: Top
    private let bottom: Bottom

    public init(alignment: HorizontalAlignment = .center, spacing: CGFloat? = nil, @ViewBuilder _ top: () -> Top, @ViewBuilder bottom: () -> Bottom) {
        self.alignment = alignment
        self.spacing = spacing
        self.top = top()
        self.bottom = bottom()
    }

    public var body: some View {
        VStack(alignment: alignment, spacing: spacing) {
            top
            Spacer()
            bottom
        }
    }
}

extension SpreadColumn where Bottom == EmptyView {
    /// What it holds at the top, and the room under it.
    public init(alignment: HorizontalAlignment = .center, spacing: CGFloat? = nil, @ViewBuilder _ top: () -> Top) {
        self.init(alignment: alignment, spacing: spacing, top, bottom: { EmptyView() })
    }
}

/// One thing to choose in Settings: what it is, what it does, and its control. On the Mac a roomy row; on the iPhone and
/// the iPad never shorter than a finger's target, in the type of the phone's lists. A row that leads somewhere is one
/// button, with its value and an arrow at its end.
public struct SettingRow<Control: View>: View {
    private let title: String
    private let about: String
    private let isLast: Bool
    private let go: (() -> Void)?
    private let control: Control

    public init(_ title: String, about: String = "", isLast: Bool = false, @ViewBuilder control: () -> Control = { EmptyView() }) {
        self.init(title, about: about, isLast: isLast, go: nil, control: control)
    }

    private init(_ title: String, about: String, isLast: Bool, go: (() -> Void)?, @ViewBuilder control: () -> Control) {
        self.title = title
        self.about = about
        self.isLast = isLast
        self.go = go
        self.control = control()
    }

    public var body: some View {
        if let go { Button(action: go) { row.contentShape(.rect) }.buttonStyle(.plain) } else { row }
    }

    private func words(_ titleStyle: TextStyle, _ aboutStyle: TextStyle, gap: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: gap) {
            Text(title).textStyle(titleStyle)
            if !about.isEmpty { Text(about).textStyle(aboutStyle, .soft).fixedSize(horizontal: false, vertical: true) }
        }
    }

    #if os(macOS)
    private var row: some View {
        VStack(spacing: 0) {
            SpreadRow(spacing: Space.xl) { words(.bodyStrong, .body, gap: Space.xs) } trailing: { control.tint(Palette.toggle) }
                .padding(.vertical, Space.l)
            if !isLast { Hairline() }
        }
    }
    #else
    private var row: some View {
        VStack(spacing: 0) {
            SpreadRow(spacing: Space.l) { words(.rowStrong, .detail, gap: Space.xxs) } trailing: { control.tint(Palette.toggle) }
                .padding(.vertical, Space.m).frame(minHeight: Metrics.touch)
            if !isLast { Hairline() }
        }
    }
    #endif
}

extension SettingRow where Control == SettingValue {
    /// A row that leads to a page of its own, as Calendar's "Allowed": the whole row is the button, its value and an
    /// arrow at its end. `value` may be empty: then only the arrow.
    public init(_ title: String, about: String = "", value: String, isLast: Bool = false, go: @escaping () -> Void) {
        self.init(title, about: about, isLast: isLast, go: go) { SettingValue(value: value, arrow: .next) }
    }
}

/// A row's glyph on a square.
public struct RowIcon: View {
    public enum Look { case file, calendar }
    private let symbol: String
    private let look: Look

    public init(_ symbol: String, look: Look) {
        self.symbol = symbol
        self.look = look
    }

    public var body: some View {
        Image(systemName: symbol).font(Typeface.symbol(14, .regular)).edgeIcon(symbol).foregroundStyle(look == .calendar ? Palette.calendar : Palette.ink)
            .frame(width: Metrics.rowIcon, height: Metrics.rowIcon).surface(look == .calendar ? .card : .quiet, radius: Metrics.controlRadius).accessibilityHidden(true)
    }
}

/// The first letter of a name on a disc, or a plus for a new one.
public struct Face: View {
    private let name: String?
    public init(_ name: String?) { self.name = name }

    public var body: some View {
        Group {
            if let name { Text(name.prefix(1).uppercased()).font(Typeface.initial).foregroundStyle(Palette.onFace) }
            // lint:allow edge-icon a mark on a face, a picture of a person and no control
            else { Image(systemName: "plus").font(Typeface.symbol(13)).foregroundStyle(Palette.mine) }
        }
        .frame(width: Metrics.face, height: Metrics.face).background(name == nil ? Palette.myBubble : Palette.face, in: .circle).accessibilityHidden(true)
    }
}

/// The line before a meeting: green while it goes on.
public struct EventMark: View {
    private let isNow: Bool
    public init(isNow: Bool) { self.isNow = isNow }

    public var body: some View {
        Capsule().fill(isNow ? Palette.hearing : Palette.faint).frame(width: Metrics.Island.timeLeft, height: Metrics.iconButton).accessibilityHidden(true)
    }
}

/// Stop while it records, Resume afterwards.
public struct RecordMark: View {
    private let isRecording: Bool
    public init(isRecording: Bool) { self.isRecording = isRecording }

    public var body: some View {
        Image(systemName: isRecording ? "stop.fill" : "record.circle").font(Typeface.symbol(isRecording ? 14 : 16)).edgeIcon(isRecording ? "Stop" : "Resume").foregroundStyle(Palette.recording).accessibilityHidden(true)
    }
}

extension View {
    /// Words someone else said, with a line beside them.
    public func quoted() -> some View {
        padding(.leading, Space.l).overlay(alignment: .leading) { Rectangle().fill(Palette.edge).frame(width: Metrics.quoteLine) }
    }

    /// A small fact in a box, such as a day.
    public func tagged() -> some View { padding(.horizontal, Space.s).frame(height: Metrics.tag).surface(.card, radius: Metrics.rowRadius) }

    /// A quiet message over a list.
    public func banner() -> some View { padding(.horizontal, Space.m).frame(minHeight: Metrics.transcriptBar).surface(.quiet, radius: Metrics.controlRadius) }
}

/// One of the pages of a note.
public struct TabTitle<Mark: View>: View {
    private let title: String
    private let isSelected: Bool
    private let isWorking: Bool
    private let mark: Mark
    private let go: () -> Void

    public init(_ title: String, isSelected: Bool, isWorking: Bool = false, go: @escaping () -> Void, @ViewBuilder mark: () -> Mark = { EmptyView() }) {
        self.title = title
        self.isSelected = isSelected
        self.isWorking = isWorking
        self.go = go
        self.mark = mark()
    }

    public var body: some View {
        Button(action: go) {
            HStack(spacing: Space.xs) {
                mark
                Text(title).textStyle(.rowStrong, isSelected ? .ink : .soft).shimmer(isWorking)
            }
            .padding(.bottom, Space.m)
            .overlay(alignment: .bottom) { if isSelected { SelectionMark(look: .line) } }
        }
        .buttonStyle(.words()).accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// The pages of a note on the iPhone and the iPad: the system's segmented control, one part at a time. The Mac's note
/// shows its pages as `TabTitle`s with a line under the chosen one, and a mark while a page is being made.
public struct PartTabs<Value: Hashable>: View {
    private struct Part: Identifiable { let id: Value, name: String }
    private let name: String
    private let parts: [Part]
    @Binding private var selection: Value

    /// `name`: what VoiceOver calls the control.
    public init(_ name: String, selection: Binding<Value>, parts: [(Value, String)]) {
        self.name = name
        self.parts = parts.map { Part(id: $0.0, name: $0.1) }
        _selection = selection
    }

    public var body: some View {
        Picker(name, selection: $selection) { ForEach(parts) { Text($0.name).tag($0.id) } }.pickerStyle(.segmented).labelsHidden()
    }
}
