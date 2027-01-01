import SwiftUI

/// A note in the phone's list: its time, and its name or first words.
public struct NoteLine: View {
    private let time: String, text: String, act: () -> Void

    public init(time: String, text: String, act: @escaping () -> Void) { (self.time, self.text, self.act) = (time, text, act) }

    public var body: some View {
        Button(action: act) {
            HStack(alignment: .top, spacing: Space.m) {
                Text(time).font(Typeface.detail).foregroundStyle(Palette.faint).frame(width: Space.xxl + Space.m, alignment: .leading)
                Text(text).font(Typeface.row).foregroundStyle(Palette.ink).lineLimit(2).frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(Space.m).contentShape(.rect)
        }
        .buttonStyle(.plain)
    }
}

/// Lines on a card, a hairline between each two.
public struct LineCard<Lines: View>: View {
    private let lines: Lines

    public init(@ViewBuilder lines: () -> Lines) { self.lines = lines() }

    public var body: some View {
        VStack(spacing: 0) {
            Group(subviews: lines) { parts in
                ForEach(parts) { part in
                    if part.id != parts.first?.id { Hairline() }
                    part
                }
            }
        }
        .background(Palette.card, in: .rect(cornerRadius: Metrics.cardRadius))
        .overlay(RoundedRectangle(cornerRadius: Metrics.cardRadius).strokeBorder(Palette.edge))
    }
}

/// A quiet line with its icon: what the keyboard may do, what the notetaker hears.
public struct IconNote: View {
    private let symbol: String, text: String

    public init(_ text: String, symbol: String) { (self.text, self.symbol) = (text, symbol) }

    public var body: some View {
        HStack(alignment: .top, spacing: Space.s) {
            Image(systemName: symbol).font(Typeface.symbol(15)).foregroundStyle(Palette.soft).edgeIcon(text).accessibilityHidden(true)
            Text(text).font(Typeface.detail).foregroundStyle(Palette.soft).fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// The phone's one big button, and the line under it.
public struct BigStart: View {
    private let name: String, symbol: String, note: String, act: () -> Void

    public init(_ name: String, symbol: String, note: String, act: @escaping () -> Void) { (self.name, self.symbol, self.note, self.act) = (name, symbol, note, act) }

    public var body: some View {
        VStack(spacing: Space.s) {
            Button(action: act) {
                HStack(spacing: Space.s) { Image(systemName: symbol).font(Typeface.symbol(20, .semibold)).edgeIcon(name); Text(name).font(Typeface.heading) }
                    .foregroundStyle(Palette.onStrong).frame(maxWidth: Metrics.Phone.start, minHeight: Metrics.Phone.pill)
                    .background(Palette.strong, in: .capsule)
            }
            .buttonStyle(.plain).accessibilityLabel(name)
            Text(note).font(Typeface.small).foregroundStyle(Palette.soft).multilineTextAlignment(.center)
        }
        .padding(.horizontal, Space.l).frame(maxWidth: .infinity)
    }
}

extension View {
    /// A page that shows its own header: no bar over it, and its navigation title names the way back to it.
    @ViewBuilder public func barHidden() -> some View {
        #if os(iOS)
        toolbar(.hidden, for: .navigationBar)
        #else
        self
        #endif
    }
}
