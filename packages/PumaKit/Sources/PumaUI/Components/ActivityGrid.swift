import PumaCore
import SwiftUI

/// Weeks of days as squares, a week a column, darker on busier days; today has a ring. Each month stands under the week it begins in.
public struct ActivityGrid: View {
    private let weeks: [[Insights.Day]]
    private let today: Date?

    public init(days: [Insights.Day]) {
        weeks = stride(from: 0, to: days.count, by: 7).map { Array(days[$0..<min($0 + 7, days.count)]) }
        today = days.last?.day
    }

    public var body: some View {
        HStack(alignment: .top, spacing: Space.xs) {
            ForEach(weeks, id: \.first?.day) { week in
                VStack(alignment: .leading, spacing: Space.xs) {
                    ForEach(week, id: \.day) { day in square(day) }
                    // The month under the week it begins in, running on over the weeks to the right without moving them.
                    Text(" ").textStyle(.small).hidden().padding(.top, Space.xs)
                        .overlay(alignment: .bottomLeading) { Text(month(of: week) ?? "").textStyle(.small, .faint).fixedSize() }
                }
            }
        }
        .accessibilityElement(children: .ignore).accessibilityLabel(summary)
    }

    private func square(_ day: Insights.Day) -> some View {
        RoundedRectangle(cornerRadius: Metrics.dayRadius).fill(Self.fill(day.level)).aspectRatio(1, contentMode: .fit)
            .overlay {
                if day.day == today { RoundedRectangle(cornerRadius: Metrics.dayRadius).strokeBorder(Palette.ink, lineWidth: Metrics.hairline) }
            }
    }

    private static func fill(_ level: Int) -> Color {
        switch level {
        case 0: Palette.edge
        case 1: Palette.hearing.opacity(Opacity.someNotes)
        case 2: Palette.hearing.opacity(Opacity.moreNotes)
        default: Palette.toggle
        }
    }

    /// The name of the month a week begins, under the first week and the first of each new month; none so near the
    /// end that it would run out of the grid.
    private func month(of week: [Insights.Day]) -> String? {
        guard let place = weeks.firstIndex(of: week), place < weeks.count - 2, let first = week.first?.day else { return nil }
        let name = { (day: Date) in day.formatted(.dateTime.month(.abbreviated)) }
        return place == 0 || weeks[place - 1].first.map { name($0.day) } != name(first) ? name(first) : nil
    }

    private var summary: String {
        let days = weeks.joined()
        return "\(days.filter { $0.level > 0 }.count) of the last \(days.count) days have a note"
    }
}
