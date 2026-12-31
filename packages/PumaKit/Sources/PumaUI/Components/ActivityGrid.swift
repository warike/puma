import PumaCore
import SwiftUI

/// Weeks of days as squares, a week a column, darker on busier days; today has a ring. Each month stands under the week it begins in.
public struct ActivityGrid: View {
    private let weeks: [[Insights.Day]]
    private let today: Date?
    /// The name of a month under each week, or nil.
    private let months: [String?]

    public init(days: [Insights.Day]) {
        weeks = stride(from: 0, to: days.count, by: 7).map { Array(days[$0..<min($0 + 7, days.count)]) }
        today = days.last?.day
        months = Self.months(weeks)
    }

    public var body: some View {
        HStack(alignment: .top, spacing: Space.xs) {
            ForEach(Array(zip(weeks, months)), id: \.0.first?.day) { week, month in
                VStack(alignment: .leading, spacing: Space.xs) {
                    ForEach(week, id: \.day) { day in square(day) }
                    // The month under the week it begins in, running on over the weeks to the right without moving them.
                    Text(" ").textStyle(.small).hidden().padding(.top, Space.xs)
                        .overlay(alignment: .bottomLeading) { Text(month ?? "").textStyle(.small, .faint).fixedSize() }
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

    /// The month under the first week of it, and under the first week of the grid when there is room before the next;
    /// none so near the end that it would run out of the grid.
    private static func months(_ weeks: [[Insights.Day]]) -> [String?] {
        let names = weeks.map { $0.first?.day.formatted(.dateTime.month(.abbreviated)) }
        var shown = names.indices.map { $0 == 0 || names[$0] != names[$0 - 1] ? names[$0] : nil }
        if let next = shown.dropFirst().firstIndex(where: { $0 != nil }), next < 3 { shown[0] = nil }
        return shown.indices.map { $0 < shown.count - 2 ? shown[$0] : nil }
    }

    private var summary: String {
        let days = weeks.joined()
        return "\(days.filter { $0.level > 0 }.count) of the last \(days.count) days have a note"
    }
}
